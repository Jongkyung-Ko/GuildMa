#!/usr/bin/env python3
"""Build a 12-frame transparent cast for every core skill.

Job skills reuse the official action still: the body holds the pose while the
effect draws on, strikes, and fades. The lord has no still, so those three
use the lord combat sprite's own frames plus a drawn effect.
"""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ACT_DIR = ROOT / "assets/sprites/skills/actions"
OUT_DIR = ROOT / "assets/sprites/skills/frames"
LORD_DIR = ROOT / "assets/sprites/characters/lord"
MANIFEST = ROOT / "data/skills/skill_frames.json"

FRAME_COUNT = 12
FPS = 12
IMPACT_FRAME = 7
MAX_H = 360
CANVAS_PAD = 96


def load_keyed_rgb(path: Path, black: int = 28) -> np.ndarray:
	im = Image.open(path).convert("RGB")
	rgb = np.asarray(im).astype(np.uint8)
	mx = rgb.max(axis=2)
	alpha = np.where(mx <= black, 0, 255).astype(np.uint8)
	# Drop the dark fringe the black plate leaves on the silhouette.
	alpha = np.where(mx <= black + 14, 0, alpha)
	return np.dstack([rgb, alpha])


def load_rgba(path: Path) -> np.ndarray:
	return np.asarray(Image.open(path).convert("RGBA"))


def effect_mask(rgba: np.ndarray) -> np.ndarray:
	"""Glow that sits outside the body, not the face, hair, or weapon."""
	rgb = rgba[:, :, :3].astype(np.int16)
	alpha = rgba[:, :, 3] > 0
	mx = rgb.max(axis=2)
	mn = rgb.min(axis=2)
	sat = (mx - mn) / np.maximum(mx, 1)
	# Midtones trace the body. Highlights and the spell sit outside that radius.
	core = alpha & (mx > 28) & (mx < 196)
	ys, xs = np.nonzero(core)
	if len(xs) < 30:
		return np.zeros(alpha.shape, dtype=bool)
	cx = float(xs.mean())
	cy = float(ys.mean())
	yy, xx = np.mgrid[0:alpha.shape[0], 0:alpha.shape[1]]
	dist = np.hypot(xx - cx, yy - cy)
	radius = float(np.percentile(dist[core], 90))
	outside = dist > radius * 1.05
	# Dim colored rims belong to the spell. Leaving them on the body draws a ghost.
	glow = alpha & outside & (sat >= 0.32) & (mx >= 42)
	hot = alpha & outside & (mx >= 220)
	return glow | hot


def split_layers(rgba: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
	mask = effect_mask(rgba)
	body = rgba.copy()
	fx = rgba.copy()
	body[mask, 3] = 0
	fx[~mask, 3] = 0
	return body, fx


def _bbox(alpha: np.ndarray) -> tuple[int, int, int, int] | None:
	ys, xs = np.nonzero(alpha > 8)
	if len(xs) == 0:
		return None
	return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def _crop(rgba: np.ndarray, box: tuple[int, int, int, int]) -> Image.Image:
	x0, y0, x1, y1 = box
	return Image.fromarray(rgba[y0:y1, x0:x1])


def _origin(mask: np.ndarray, side: str) -> tuple[float, float]:
	ys, xs = np.nonzero(mask)
	if len(xs) == 0:
		h, w = mask.shape
		return w / 2, h / 2
	if side == "left":
		cut = np.quantile(xs, 0.12)
		sel = xs <= cut
	elif side == "bottom":
		cut = np.quantile(ys, 0.82)
		sel = ys >= cut
	else:
		sel = np.ones(len(xs), dtype=bool)
	return float(xs[sel].mean()), float(ys[sel].mean())


def reveal(mask: np.ndarray, mode: str, t: float, origin: tuple[float, float]) -> np.ndarray:
	if t >= 0.999:
		return mask
	if t <= 0.0:
		return np.zeros_like(mask)
	h, w = mask.shape
	yy, xx = np.mgrid[0:h, 0:w]
	if mode == "sweep":
		xs = np.nonzero(mask)[1]
		x0, x1 = int(xs.min()), int(xs.max())
		cut = x0 + (x1 - x0) * t
		return mask & (xx <= cut)
	if mode == "rise":
		ys = np.nonzero(mask)[0]
		y0, y1 = int(ys.min()), int(ys.max())
		# Draw the blade upward from the impact point.
		cut = y1 - (y1 - y0) * t
		return mask & (yy >= cut)
	if mode == "ring":
		cx, cy = origin
		ang = np.arctan2(yy - cy, xx - cx)
		start = -np.pi / 2
		rel = np.mod(ang - start, 2 * np.pi)
		return mask & (rel <= (2 * np.pi * t))
	cx, cy = origin
	dist = np.hypot(xx - cx, yy - cy)
	active = dist[mask]
	limit = float(active.max()) * t if active.size else 0.0
	return mask & (dist <= limit)


def scale_around(im: Image.Image, scale: float, anchor: tuple[float, float], canvas: tuple[int, int]) -> Image.Image:
	if abs(scale - 1.0) < 0.01:
		out = Image.new("RGBA", canvas, (0, 0, 0, 0))
		out.paste(im, (0, 0), im)
		return out
	w, h = im.size
	nw = max(1, int(round(w * scale)))
	nh = max(1, int(round(h * scale)))
	scaled = im.resize((nw, nh), Image.NEAREST)
	ax, ay = anchor
	ox = int(round(ax - ax * scale))
	oy = int(round(ay - ay * scale))
	out = Image.new("RGBA", canvas, (0, 0, 0, 0))
	out.paste(scaled, (ox, oy), scaled)
	return out


def with_alpha(im: Image.Image, alpha_scale: float) -> Image.Image:
	if alpha_scale >= 0.999:
		return im
	arr = np.array(im)
	arr[:, :, 3] = (arr[:, :, 3].astype(np.float32) * alpha_scale).astype(np.uint8)
	return Image.fromarray(arr)


def paste(base: Image.Image, over: Image.Image, dx: int, dy: int) -> None:
	if dx == 0 and dy == 0:
		base.alpha_composite(over)
		return
	shifted = Image.new("RGBA", base.size, (0, 0, 0, 0))
	shifted.paste(over, (dx, dy), over)
	base.alpha_composite(shifted)


def blank_like(h: int, w: int) -> Image.Image:
	return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def pad_image(im: Image.Image, pad: int) -> Image.Image:
	w, h = im.size
	out = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
	out.paste(im, (pad, pad), im)
	return out


def _sample(keys: list, count: int) -> list:
	"""Spread a short key list across `count` frames."""
	out = []
	last = len(keys) - 1
	for i in range(count):
		x = 0.0 if count == 1 else i * last / (count - 1)
		a = int(x)
		b = min(a + 1, last)
		t = x - a
		ka, kb = keys[a], keys[b]
		if isinstance(ka, tuple):
			out.append((
				int(round(ka[0] + (kb[0] - ka[0]) * t)),
				int(round(ka[1] + (kb[1] - ka[1]) * t)),
			))
		else:
			out.append(ka + (kb - ka) * t)
	return out


def compose_from_still(src: Path, mode: str) -> list[Image.Image]:
	rgba = load_keyed_rgb(src)
	body_a, fx_a = split_layers(rgba)
	mask = fx_a[:, :, 3] > 0
	if int(mask.sum()) < 40:
		# No separable glow: pulse the whole plate so the cast still changes.
		mask = rgba[:, :, 3] > 0
		fx_a = rgba.copy()
		body_a = rgba.copy()
		body_a[:, :, 3] = 0
	origin_side = "bottom" if mode == "rise" else "left"
	ox, oy = _origin(mask, origin_side if mode in ("radial", "rise", "grow") else "center")
	if mode == "ring":
		bys, bxs = np.nonzero(body_a[:, :, 3] > 0)
		ox = float(bxs.mean()) if len(bxs) else ox
		oy = float(bys.mean()) if len(bys) else oy
	body = Image.fromarray(body_a)
	h, w = rgba.shape[:2]
	body = pad_image(body, CANVAS_PAD)
	fx_im = pad_image(Image.fromarray(fx_a), CANVAS_PAD)
	ox += CANVAS_PAD
	oy += CANVAS_PAD
	H, W = body.size[1], body.size[0]
	mask_p = np.zeros((H, W), dtype=bool)
	mask_p[CANVAS_PAD:CANVAS_PAD + h, CANVAS_PAD:CANVAS_PAD + w] = mask

	shifts = _sample({
		"sweep": [(-28, 8), (-14, 4), (0, 0), (18, -6), (10, 0), (0, 2)],
		"dash": [(-70, 10), (-24, 4), (20, -2), (78, -8), (108, 0), (86, 6)],
		"rise": [(-6, 10), (-2, 4), (4, 0), (8, -8), (2, -2), (0, 2)],
		"radial": [(0, 2), (-2, 0), (2, -2), (4, 0), (0, 0), (0, 2)],
		"grow": [(0, 4), (0, 2), (0, 0), (0, -2), (0, 0), (0, 2)],
		"ring": [(0, 6), (2, 2), (0, -2), (-2, 0), (0, 0), (0, 2)],
		"aura": [(0, 2), (0, 0), (0, -2), (0, 0), (0, 0), (0, 2)],
	}[mode], FRAME_COUNT)
	reveal_t = _sample({
		"sweep": [0.0, 0.28, 0.62, 1.0, 1.0, 1.0],
		"dash": [0.0, 0.2, 0.55, 1.0, 1.0, 1.0],
		"rise": [0.0, 0.15, 0.45, 1.0, 1.0, 1.0],
		"radial": [0.0, 0.22, 0.55, 1.0, 1.0, 1.0],
		"grow": [0.0, 0.35, 0.7, 1.0, 1.0, 1.0],
		"ring": [0.0, 0.34, 0.67, 1.0, 1.0, 1.0],
		"aura": [0.0, 0.4, 0.75, 1.0, 1.0, 1.0],
	}[mode], FRAME_COUNT)
	scales = _sample({
		"sweep": [1, 1, 1, 1, 1.04, 1.1],
		"dash": [1, 1, 1, 1, 1.05, 1.12],
		"rise": [0.7, 0.85, 1, 1, 1.08, 1.16],
		"radial": [0.55, 0.75, 0.9, 1, 1.06, 1.14],
		"grow": [0.2, 0.45, 0.75, 1, 1.08, 1.2],
		"ring": [0.92, 0.96, 1, 1.04, 1.12, 1.22],
		"aura": [0.88, 0.94, 1, 1.04, 1.08, 1.02],
	}[mode], FRAME_COUNT)
	alphas = _sample([0.0, 0.75, 1.0, 1.0, 0.72, 0.28], FRAME_COUNT)
	reveal_mode = {
		"sweep": "sweep",
		"dash": "sweep",
		"rise": "rise",
		"radial": "radial",
		"grow": "radial",
		"ring": "ring",
		"aura": "ring",
	}[mode]

	frames: list[Image.Image] = []
	for i in range(FRAME_COUNT):
		base = blank_like(H, W)
		dx, dy = shifts[i]
		if mode == "dash" and i >= FRAME_COUNT // 3:
			for back, fade in ((2, 0.28), (1, 0.45)):
				paste(base, with_alpha(body, fade), dx - back * 36, dy + back * 4)
		paste(base, body, dx, dy)
		shown = reveal(mask_p, reveal_mode, reveal_t[i], (ox, oy))
		fx_frame = np.array(fx_im)
		fx_frame[:, :, 3] = np.where(shown, fx_frame[:, :, 3], 0)
		fx_pic = Image.fromarray(fx_frame)
		fx_pic = scale_around(fx_pic, scales[i], (ox, oy), (W, H))
		fx_pic = with_alpha(fx_pic, alphas[i])
		paste(base, fx_pic, dx // 3, dy // 3)
		frames.append(base)
	return _fit(frames)


def _fit(frames: list[Image.Image]) -> list[Image.Image]:
	union = np.zeros(frames[0].size[::-1], dtype=bool)
	arrays = [np.array(fr) for fr in frames]
	for arr in arrays:
		union |= arr[:, :, 3] > 8
	box = _bbox(np.where(union, 255, 0).astype(np.uint8))
	if box is None:
		return frames
	x0, y0, x1, y1 = box
	pad = 8
	x0 = max(0, x0 - pad)
	y0 = max(0, y0 - pad)
	x1 = min(frames[0].size[0], x1 + pad)
	y1 = min(frames[0].size[1], y1 + pad)
	cropped = [Image.fromarray(a[y0:y1, x0:x1]) for a in arrays]
	h = cropped[0].size[1]
	if h > MAX_H:
		scale = MAX_H / h
		cropped = [
			im.resize((max(1, int(im.size[0] * scale)), MAX_H), Image.NEAREST)
			for im in cropped
		]
	# Identical canvas. Nearest resize can differ by a pixel; pad to the max.
	mw = max(im.size[0] for im in cropped)
	mh = max(im.size[1] for im in cropped)
	fitted = []
	for im in cropped:
		if im.size == (mw, mh):
			fitted.append(im)
			continue
		canvas = Image.new("RGBA", (mw, mh), (0, 0, 0, 0))
		canvas.paste(im, (0, 0), im)
		fitted.append(canvas)
	return fitted


def _largest_sprite(im: Image.Image) -> Image.Image:
	"""Drop the stray partial body baked into the right edge of some lord frames."""
	arr = np.array(im)
	alpha = arr[:, :, 3] > 16
	seen = np.zeros(alpha.shape, dtype=bool)
	best = None
	best_n = 0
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
				if ny < 0 or nx < 0 or ny >= alpha.shape[0] or nx >= alpha.shape[1]:
					continue
				if seen[ny, nx] or not alpha[ny, nx]:
					continue
				seen[ny, nx] = True
				stack.append((ny, nx))
		if len(cells) > best_n:
			best_n = len(cells)
			best = cells
	if best is None or best_n == int(alpha.sum()):
		return im
	keep = np.zeros(alpha.shape, dtype=bool)
	for y, x in best:
		keep[y, x] = True
	arr[:, :, 3] = np.where(keep, arr[:, :, 3], 0)
	box = _bbox(arr[:, :, 3])
	if box is None:
		return im
	x0, y0, x1, y1 = box
	return Image.fromarray(arr[y0:y1, x0:x1])


def _lord_sprite(index: int, scale: int = 3) -> Image.Image:
	im = _largest_sprite(Image.open(LORD_DIR / f"combat_{index:02d}.png").convert("RGBA"))
	return im.resize((im.size[0] * scale, im.size[1] * scale), Image.NEAREST)


def _draw_ring(base: Image.Image, cx: int, cy: int, radius: float, color: tuple[int, int, int], width: float, alpha: float) -> None:
	arr = np.array(base)
	h, w = arr.shape[:2]
	yy, xx = np.ogrid[0:h, 0:w]
	dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
	band = (dist >= radius - width) & (dist <= radius + width)
	a = (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
	dst_a = arr[:, :, 3].astype(np.float32)
	src_a = np.where(band, a, 0).astype(np.float32) / 255.0
	out_a = src_a + dst_a / 255.0 * (1 - src_a)
	for c in range(3):
		dst = arr[:, :, c].astype(np.float32) / 255.0
		src = color[c] / 255.0
		arr[:, :, c] = np.where(out_a > 0, (src * src_a + dst * (dst_a / 255.0) * (1 - src_a)) / np.maximum(out_a, 1e-4) * 255, 0).astype(np.uint8)
	arr[:, :, 3] = (out_a * 255).astype(np.uint8)
	base.paste(Image.fromarray(arr))


def _draw_streaks(base: Image.Image, x: int, y: int, reach: int, alpha: float) -> None:
	arr = np.array(base)
	h, w = arr.shape[:2]
	color = (255, 236, 170)
	a = int(255 * alpha)
	for i, yy in enumerate(range(y - 28, y + 36, 16)):
		x1 = max(0, x - reach - i * 10)
		x2 = max(0, x - 8)
		yy0 = min(h - 1, max(0, yy))
		arr[yy0:yy0 + 3, x1:x2, 0] = color[0]
		arr[yy0:yy0 + 3, x1:x2, 1] = color[1]
		arr[yy0:yy0 + 3, x1:x2, 2] = color[2]
		arr[yy0:yy0 + 3, x1:x2, 3] = a
	base.paste(Image.fromarray(arr))


def compose_lord(kind: str) -> list[Image.Image]:
	canvas = (760, 460)
	if kind == "command":
		pose_keys = [3, 4, 5, 6, 6, 5]
		shift_keys = [(0, 0), (0, -4), (6, -8), (10, -6), (4, 0), (0, 0)]
	elif kind == "guard":
		pose_keys = [2, 3, 3, 4, 3, 2]
		shift_keys = [(0, 0), (0, 0), (0, -2), (0, 0), (0, 0), (0, 2)]
	else:
		pose_keys = [4, 5, 6, 7, 6, 5]
		shift_keys = [(-20, 4), (10, 0), (50, -6), (110, -10), (90, -4), (60, 0)]
	poses = [int(round(v)) for v in _sample(pose_keys, FRAME_COUNT)]
	shifts = _sample(shift_keys, FRAME_COUNT)
	frames = []
	for i in range(FRAME_COUNT):
		u = i / max(1, FRAME_COUNT - 1)
		base = Image.new("RGBA", canvas, (0, 0, 0, 0))
		sprite = _lord_sprite(poses[i])
		dx, dy = shifts[i]
		sx = 150 + dx
		sy = canvas[1] - sprite.size[1] - 36 + dy
		if kind == "charge":
			_draw_streaks(base, sx + 8, sy + sprite.size[1] // 2, int(24 + u * 180), 0.25 + 0.55 * u)
		base.paste(sprite, (sx, sy), sprite)
		cx = sx + int(sprite.size[0] * 0.40)
		cy = sy + int(sprite.size[1] * 0.42)
		if kind == "command":
			color = (255, 214, 80)
			for n, radius in enumerate((28 + u * 90, 48 + u * 110)):
				_draw_ring(base, cx, cy, radius, color, 3, max(0.15, 0.9 - u * 0.55) * (1 if n == 0 else 0.65))
		elif kind == "guard":
			color = (90, 190, 255)
			_draw_ring(base, cx + 70, cy, 36 + u * 70, color, 4, 0.35 + u * 0.5)
			_draw_ring(base, cx + 70, cy, 18 + u * 30, (180, 230, 255), 2, 0.45 + u * 0.2)
		else:
			flash = max(0.0, 1.0 - abs(i - IMPACT_FRAME) * 0.22)
			_draw_ring(base, cx + sprite.size[0] // 3, cy + 8, 8 + u * 22, (255, 244, 190), 3, flash)
		frames.append(base)
	return _fit(frames)


JOB_SKILLS = {
	"SK_TNK_001": "grow",
	"SK_TNK_002": "ring",
	"SK_TNK_003": "aura",
	"SK_DPS_001": "sweep",
	"SK_DPS_002": "dash",
	"SK_DPS_003": "rise",
	"SK_HLR_001": "grow",
	"SK_HLR_002": "ring",
	"SK_HLR_003": "grow",
	"SK_MAG_001": "radial",
	"SK_MAG_002": "grow",
	"SK_MAG_003": "radial",
}

LORD_SKILLS = {
	"SK_LRD_001": "command",
	"SK_LRD_002": "guard",
	"SK_LRD_003": "charge",
}

NAMES = {
	"SK_LRD_001": "지휘",
	"SK_LRD_002": "수비",
	"SK_LRD_003": "돌격",
	"SK_TNK_001": "방패 막기",
	"SK_TNK_002": "도발",
	"SK_TNK_003": "견고함",
	"SK_DPS_001": "연속 베기",
	"SK_DPS_002": "급습",
	"SK_DPS_003": "일섬",
	"SK_HLR_001": "치유",
	"SK_HLR_002": "축복",
	"SK_HLR_003": "보호막",
	"SK_MAG_001": "마력탄",
	"SK_MAG_002": "화염구",
	"SK_MAG_003": "냉기탄",
}


def anchor_of(frame: Image.Image) -> list[float]:
	arr = np.array(frame)
	ys, xs = np.nonzero(arr[:, :, 3] > 16)
	w, h = frame.size
	if len(xs) == 0:
		return [0.5, 1.0]
	# Feet: bottom-center of the opaque silhouette.
	return [round(float(xs.mean()) / w, 4), round(float(ys.max()) / h, 4)]


def save_skill(skill_id: str, frames: list[Image.Image]) -> dict:
	folder = OUT_DIR / skill_id
	folder.mkdir(parents=True, exist_ok=True)
	names = []
	for i, frame in enumerate(frames):
		name = f"frame_{i:02d}.png"
		frame.save(folder / name)
		names.append(name)
	return {
		"name": NAMES[skill_id],
		"dir": f"res://assets/sprites/skills/frames/{skill_id}",
		"frames": names,
		"impact_frame": IMPACT_FRAME,
		"anchor": anchor_of(frames[IMPACT_FRAME]),
	}


def main() -> None:
	OUT_DIR.mkdir(parents=True, exist_ok=True)
	skills = {}
	for skill_id, mode in JOB_SKILLS.items():
		src = ACT_DIR / f"{skill_id}_ACT.png"
		frames = compose_from_still(src, mode)
		skills[skill_id] = save_skill(skill_id, frames)
		print(skill_id, frames[0].size, mode)
	for skill_id, kind in LORD_SKILLS.items():
		frames = compose_lord(kind)
		skills[skill_id] = save_skill(skill_id, frames)
		print(skill_id, frames[0].size, kind)
	manifest = {
		"fps": FPS,
		"frame_count": FRAME_COUNT,
		"loop": False,
		"skills": skills,
	}
	MANIFEST.parent.mkdir(parents=True, exist_ok=True)
	MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
	print("wrote", MANIFEST)


if __name__ == "__main__":
	main()
