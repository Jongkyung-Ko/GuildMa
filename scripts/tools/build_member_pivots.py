#!/usr/bin/env python3
"""Measure the bench (motion_drafts) combat packs and write their foot pivot and
body scale into data/combat/sprite_pivots.json under "members".

The bench packs are drawn 82-113 px tall while the five lead sheets are 81-91 px,
and combat used to draw every ally at one scale with the lead job's pivot. The
scale stored here brings every bench member to one standing height.

    python3 scripts/tools/build_member_pivots.py
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
DRAFTS = ROOT / "assets/sprites/characters/motion_drafts"
LOOK_KITS = ROOT / "assets/sprites/characters/look_kits"
PIVOTS = ROOT / "data/combat/sprite_pivots.json"

ALPHA = 40
# Head-to-foot height every bench member is scaled to, in sheet px. The lord
# sheet stands 91 px tall, so the bench lines up with the party leader.
TARGET_BODY = 92.0
# Dwarves stay shorter, like the lead tank (82 px). Heavy look-kit tanks reuse that short sheet.
TARGET_OVERRIDE = {
	"tank_orin": 84.0,
	"elf_tank_heavy": 84.0,
	"orc_tank_heavy": 84.0,
}
FOOT_ROWS = 4
# Cast origin: the leading edge of the upper body (staff head, torch, raised hand).
MUZZLE_BAND = 0.6
MUZZLE_COLS = 6


def _largest(alpha: np.ndarray) -> np.ndarray:
	"""Largest 4-connected blob, so baked sparks never count as head or feet."""
	seen = np.zeros(alpha.shape, dtype=bool)
	best: list[tuple[int, int]] = []
	ys, xs = np.nonzero(alpha)
	for y, x in zip(ys.tolist(), xs.tolist()):
		if seen[y, x]:
			continue
		stack = [(y, x)]
		seen[y, x] = True
		cells = []
		while stack:
			cy, cx = stack.pop()
			cells.append((cy, cx))
			for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
				if 0 <= ny < alpha.shape[0] and 0 <= nx < alpha.shape[1] and alpha[ny, nx] and not seen[ny, nx]:
					seen[ny, nx] = True
					stack.append((ny, nx))
		if len(cells) > len(best):
			best = cells
	keep = np.zeros(alpha.shape, dtype=bool)
	for y, x in best:
		keep[y, x] = True
	return keep


def measure(folder: Path) -> dict:
	im = Image.open(folder / "combat_00.png").convert("RGBA")
	body = _largest(np.array(im)[:, :, 3] > ALPHA)
	ys, xs = np.nonzero(body)
	top, bottom = int(ys.min()), int(ys.max())
	feet = xs[ys > bottom - FOOT_ROWS]
	foot_x = (int(feet.min()) + int(feet.max())) / 2.0
	height = bottom - top + 1
	target = TARGET_OVERRIDE.get(folder.name, TARGET_BODY)
	pivot = [int(round(foot_x)), bottom + 1]
	upper = ys < top + height * MUZZLE_BAND
	lead = upper & (xs > int(xs[upper].max()) - MUZZLE_COLS)
	return {
		"canvas": [im.size[0], im.size[1]],
		"pivot": pivot,
		"body_height": height,
		"scale": round(target / height, 4),
		"muzzle": [
			int(round(float(xs[lead].mean()))) - pivot[0],
			int(round(float(ys[lead].mean()))) - pivot[1],
		],
	}


def main() -> None:
	doc = json.loads(PIVOTS.read_text(encoding="utf-8"))
	members = {}
	folders = []
	if DRAFTS.is_dir():
		folders.extend(p for p in DRAFTS.iterdir() if (p / "combat_00.png").exists())
	if LOOK_KITS.is_dir():
		folders.extend(p for p in LOOK_KITS.iterdir() if (p / "combat_00.png").exists())
	for folder in sorted(folders, key=lambda p: p.name):
		row = measure(folder)
		members[folder.name] = row
		print(
			f"{folder.name:16s} pivot {row['pivot']} body {row['body_height']:3d} "
			f"scale {row['scale']} muzzle {row['muzzle']}"
		)
	doc["version"] = max(int(doc.get("version", 0)), 8)
	doc["member_target_body"] = TARGET_BODY
	doc["members"] = members
	PIVOTS.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
	print("wrote", PIVOTS)


if __name__ == "__main__":
	main()
