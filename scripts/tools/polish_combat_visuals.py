#!/usr/bin/env python3
"""Polish hunt visuals so allies and monsters sit in the same forest scene.

Three passes, meant to run in order:

  1. opaque-leads   — lead combat sheets (and lord casts) ship with a body-wide
                      ~90% alpha; harden so the ground no longer shows through.
  2. soften-outlines — bench packs bake a heavy black rim; recolor it toward the
                      nearby body so the silhouette matches the soft forest BG.
  3. polish-monsters — wolf/goblin/slime are 84×96 and muddy; 2× nearest upscale,
                      clean the rim, and add a warm soft outline like the allies.

    python3 scripts/tools/polish_combat_visuals.py opaque-leads
    python3 scripts/tools/polish_combat_visuals.py soften-outlines
    python3 scripts/tools/polish_combat_visuals.py polish-monsters
    python3 scripts/tools/polish_combat_visuals.py all
"""
from __future__ import annotations

import argparse
import shutil
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CHAR = ROOT / "assets/sprites/characters"
DRAFTS = CHAR / "motion_drafts"
MONSTERS = ROOT / "assets/sprites/monsters"
LORD_CASTS = ROOT / "assets/sprites/skills/frames"
BACKUP = ROOT / "artifacts/polish_backups"

ALPHA_KEEP = 64  # below this → transparent; at/above → solid body
OUTLINE_LUM = 38  # "black rim" luminance ceiling
OUTLINE_BAND = 2  # how many pixels inward from the silhouette count as rim
FOREST_INK = np.array([48, 42, 32], dtype=np.float32)  # warm dark, not pure black
MONSTER_SCALE = 2
MONSTER_INK = np.array([56, 48, 36], dtype=np.float32)


def _arr(path: Path) -> np.ndarray:
	return np.array(Image.open(path).convert("RGBA"))


def _save(path: Path, arr: np.ndarray) -> None:
	path.parent.mkdir(parents=True, exist_ok=True)
	Image.fromarray(arr).save(path)


def _backup(path: Path, tag: str) -> None:
	rel = path.relative_to(ROOT)
	dest = BACKUP / tag / rel
	if dest.exists():
		return
	dest.parent.mkdir(parents=True, exist_ok=True)
	shutil.copy2(path, dest)


def _opaque_body(arr: np.ndarray, keep: int = ALPHA_KEEP) -> np.ndarray:
	out = arr.copy()
	a = out[:, :, 3]
	out[:, :, 3] = np.where(a >= keep, 255, 0).astype(np.uint8)
	return out


def _luminance(rgb: np.ndarray) -> np.ndarray:
	r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
	return 0.2126 * r + 0.7152 * g + 0.0722 * b


def _dilate(mask: np.ndarray, n: int = 1) -> np.ndarray:
	out = mask
	for _ in range(n):
		p = np.pad(out, 1, constant_values=False)
		out = (
			p[1:-1, 1:-1]
			| p[:-2, 1:-1]
			| p[2:, 1:-1]
			| p[1:-1, :-2]
			| p[1:-1, 2:]
		)
	return out


def _erode(mask: np.ndarray, n: int = 1) -> np.ndarray:
	out = mask
	for _ in range(n):
		p = np.pad(out, 1, constant_values=False)
		out = (
			p[1:-1, 1:-1]
			& p[:-2, 1:-1]
			& p[2:, 1:-1]
			& p[1:-1, :-2]
			& p[1:-1, 2:]
		)
	return out


def _silhouette(arr: np.ndarray, thresh: int = ALPHA_KEEP) -> np.ndarray:
	return arr[:, :, 3] >= thresh


def soften_outline(arr: np.ndarray) -> np.ndarray:
	"""Recolor near-black rim pixels toward a warm ink mixed with local body color."""
	out = arr.copy().astype(np.float32)
	body = _silhouette(arr)
	if not body.any():
		return arr
	rim = body & ~_erode(body, OUTLINE_BAND)
	lum = _luminance(out)
	dark = rim & (lum < OUTLINE_LUM)
	if not dark.any():
		# Still nudge pure-black interior rim that survived a soft export.
		dark = rim & (lum < OUTLINE_LUM + 12) & (out[:, :, 0] < 50) & (out[:, :, 1] < 50) & (out[:, :, 2] < 50)
	if not dark.any():
		return arr

	# Neighbor color: mean of non-dark body pixels in a 5×5 window around each dark pixel.
	ys, xs = np.nonzero(dark)
	body_color = out[:, :, :3].copy()
	safe = body & ~dark
	for y, x in zip(ys.tolist(), xs.tolist()):
		y0, y1 = max(0, y - 2), min(arr.shape[0], y + 3)
		x0, x1 = max(0, x - 2), min(arr.shape[1], x + 3)
		patch = safe[y0:y1, x0:x1]
		if not patch.any():
			ink = FOREST_INK
		else:
			ink = body_color[y0:y1, x0:x1][patch].mean(axis=0) * 0.35 + FOREST_INK * 0.65
		out[y, x, :3] = ink
		out[y, x, 3] = 255.0
	return np.clip(out, 0, 255).astype(np.uint8)


def polish_monster_frame(arr: np.ndarray) -> np.ndarray:
	"""2× nearest upscale, solid alpha, one warm outer ring — leave fur alone.

	Earlier passes recolored dark fur as if it were a comic outline and left the
	wolf covered in black blocks. The body pixels stay as painted; we only add
	clarity by resolution, a light saturation lift, and a soft outer ink.
	"""
	im = Image.fromarray(arr)
	w, h = im.size
	big = im.resize((w * MONSTER_SCALE, h * MONSTER_SCALE), Image.NEAREST)
	out = np.array(big).astype(np.float32)
	body = out[:, :, 3] >= 40
	out[:, :, 3] = np.where(body, 255, 0).astype(np.float32)

	# Slight saturation lift so the muddier packs sit nearer the ally palette.
	rgb = out[:, :, :3]
	if body.any():
		gray = rgb.mean(axis=2, keepdims=True)
		rgb = np.clip(gray + (rgb - gray) * 1.22, 0, 255)
		out[:, :, :3] = rgb

	# One-pixel warm outline *outside* the silhouette only.
	outer = _dilate(body, 1) & ~body
	out[outer, :3] = MONSTER_INK
	out[outer, 3] = 255.0
	return np.clip(out, 0, 255).astype(np.uint8)


def opaque_leads() -> None:
	jobs = ["mage", "tank", "dps", "healer", "lord"]
	n = 0
	for job in jobs:
		folder = CHAR / job
		for path in sorted(folder.glob("combat_*.png")):
			_backup(path, "opaque-leads")
			before = _arr(path)
			after = _opaque_body(before)
			_save(path, after)
			n += 1
			body = after[:, :, 3] >= ALPHA_KEEP
			soft = ((before[:, :, 3] >= ALPHA_KEEP) & (before[:, :, 3] < 255)).sum()
			print(f"  {path.relative_to(ROOT)} soft→solid {soft} px, body {int(body.sum())}")
	# Lord casts are ×3 of the lord sheet; harden any already-built frames too.
	for sid in ("SK_LRD_001", "SK_LRD_002", "SK_LRD_003"):
		folder = LORD_CASTS / sid
		if not folder.is_dir():
			continue
		for path in sorted(folder.glob("frame_*.png")):
			_backup(path, "opaque-leads")
			_save(path, _opaque_body(_arr(path)))
			n += 1
			print(f"  {path.relative_to(ROOT)}")
	print(f"opaque-leads: {n} files")


def soften_outlines() -> None:
	n = 0
	# Lead sheets first — same warm ink so the party does not split into two outline styles.
	for job in ("mage", "tank", "dps", "healer", "lord"):
		folder = CHAR / job
		for path in sorted(folder.glob("combat_*.png")):
			_backup(path, "soften-outlines")
			before = _arr(path)
			after = soften_outline(_opaque_body(before))
			_save(path, after)
			n += 1
			print(f"  lead/{job}/{path.name}")
	for folder in sorted(p for p in DRAFTS.iterdir() if p.is_dir()):
		for path in sorted(folder.glob("combat_*.png")):
			_backup(path, "soften-outlines")
			before = _arr(path)
			# Harden any soft fringe first so rim detection is clean.
			solid = _opaque_body(before)
			after = soften_outline(solid)
			_save(path, after)
			n += 1
			bl = _luminance(before.astype(np.float32))
			al = _luminance(after.astype(np.float32))
			body = after[:, :, 3] >= ALPHA_KEEP
			rim = body & ~_erode(body, OUTLINE_BAND)
			was = int(((bl < OUTLINE_LUM) & rim).sum())
			now = int(((al < OUTLINE_LUM) & rim).sum())
			print(f"  {folder.name}/{path.name}: dark_rim {was} → {now}")
	print(f"soften-outlines: {n} files")


def polish_monsters() -> None:
	n = 0
	for kind in ("wolf", "goblin", "slime"):
		folder = MONSTERS / kind
		if not folder.is_dir():
			continue
		for path in sorted(folder.glob("frame_*.png")):
			_backup(path, "polish-monsters")
			before = _arr(path)
			after = polish_monster_frame(before)
			_save(path, after)
			n += 1
			print(
				f"  {kind}/{path.name}: {before.shape[1]}x{before.shape[0]} → "
				f"{after.shape[1]}x{after.shape[0]}"
			)
	print(f"polish-monsters: {n} files")


def main() -> None:
	parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	parser.add_argument(
		"step",
		choices=["opaque-leads", "soften-outlines", "polish-monsters", "all"],
		help="Which polish pass to run",
	)
	args = parser.parse_args()
	steps = (
		["opaque-leads", "soften-outlines", "polish-monsters"]
		if args.step == "all"
		else [args.step]
	)
	for step in steps:
		print(f"=== {step} ===")
		{"opaque-leads": opaque_leads, "soften-outlines": soften_outlines, "polish-monsters": polish_monsters}[
			step
		]()


if __name__ == "__main__":
	main()
