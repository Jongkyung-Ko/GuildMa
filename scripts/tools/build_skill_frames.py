#!/usr/bin/env python3
"""Build a 12-frame transparent cast for every core skill.

Job skills reuse the official action still. Garen, Lisa, and Seira peel the
spell off the body and play a real wind-up, strike, and fade. The other jobs
keep a lighter pass: the body holds while the effect draws on. The lord has
no still, so those three use the lord combat sprite plus a drawn effect.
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
PIVOTS = ROOT / "data/combat/sprite_pivots.json"

FRAME_COUNT = 12
FPS = 12
IMPACT_FRAME = 7
HIT_FRAMES = {"SK_DPS_001": [2, 6, 10]}  # One drawn slash per hit.
MAX_H = 360
CANVAS_PAD = 96


def load_keyed_rgb(path: Path, plate: int = 10, body: int = 48) -> np.ndarray:
	"""Key the black ACT plate without shaving the character's dark outline.

	A hard mx<=42 cut removes hat/cloak ink and leaves grass showing through the
	silhouette during casts. Keep dark rim pixels that touch the solid body.
	"""
	im = Image.open(path).convert("RGB")
	rgb = np.asarray(im).astype(np.uint8)
	mx = rgb.max(axis=2)
	solid = mx > body
	ring = _dilate(solid, 2)
	outline = (mx > plate) & ~solid & ring
	alpha = np.where(solid | outline, 255, 0).astype(np.uint8)
	return np.dstack([rgb, alpha])


def load_rgba(path: Path) -> np.ndarray:
	return np.asarray(Image.open(path).convert("RGBA"))


def _row_runs(xs: np.ndarray) -> list[tuple[int, int]]:
	"""Contiguous opaque runs along one scanline."""
	if len(xs) == 0:
		return []
	runs: list[tuple[int, int]] = []
	start = int(xs[0])
	prev = int(xs[0])
	for x in xs[1:]:
		x = int(x)
		if x - prev > 2:
			runs.append((start, prev))
			start = x
		prev = x
	runs.append((start, prev))
	return runs


def _is_character_ink(rgb: np.ndarray) -> bool:
	"""Hat / cape / hair ink — not bright spell fire."""
	r, g, b = int(rgb[0]), int(rgb[1]), int(rgb[2])
	mx = max(r, g, b)
	# Bright yellow/orange/white spell cores stay.
	if r > 170 and g > 90 and r > b + 35 and g > b + 10:
		return False
	if mx > 220 and abs(r - g) < 40 and abs(g - b) < 40:
		return False
	# Purple hat / dark cloak / red lining / hair.
	if b > 55 and r < 160 and g < 100 and b + 5 > g:
		return True
	if r > 70 and g < 75 and b < 75 and r > g + 25:
		return True
	if r > 100 and g > 60 and b < 70 and r > g and mx < 200:
		return True
	if mx < 90:
		return True
	return False


def clean_right_rim_ghost(rgba: np.ndarray) -> np.ndarray:
	"""Drop thin far-right hat/cloak afterimages separated by a gap.

	Only clears trailing runs past the bulk of the silhouette. Mid-body cape
	folds also look like 'thin run after a gap'; clearing those severs the
	waist and keep_largest then drops the legs (floating hat/cape only).
	"""
	out = rgba.copy()
	op0 = out[:, :, 3] > 40
	if not op0.any():
		return out
	# Far-right only — past the main mass, not through the torso/cloak.
	far = float(np.percentile(np.nonzero(op0)[1], 92))
	h, _w = out.shape[:2]
	for _pass in range(2):
		a = out[:, :, 3]
		for y in range(h):
			xs = np.nonzero(a[y] > 40)[0]
			runs = _row_runs(xs)
			if len(runs) < 2:
				continue
			while len(runs) >= 2:
				lw = runs[-1][1] - runs[-1][0] + 1
				gap = runs[-1][0] - runs[-2][1] - 1
				x0, x1 = runs[-1]
				if not (lw <= 24 and 3 <= gap <= 70 and x0 >= far):
					break
				seg = out[y, x0 : x1 + 1]
				opaque = seg[:, 3] > 40
				if not opaque.any():
					break
				ink = seg[opaque, :3]
				charish = sum(1 for px in ink if _is_character_ink(px))
				if charish < max(1, int(0.55 * len(ink))):
					break
				out[y, x0 : x1 + 1, 3] = 0
				xs = np.nonzero(out[y, :, 3] > 40)[0]
				runs = _row_runs(xs)
	return out


def clean_left_rim_ghost(rgba: np.ndarray) -> np.ndarray:
	"""Drop the baked-in left afterimage on mage ACT stills.

	AI stills often leave a thin opaque→gap→opaque double rim on the cape/hat.
	Over grass that reads as a sliding rectangular ghost behind the caster.
	"""
	out = rgba.copy()
	h, w = out.shape[:2]
	a = out[:, :, 3]
	# Two passes: clearing a sliver can expose another behind it.
	for _pass in range(2):
		a = out[:, :, 3]
		for y in range(h):
			xs = np.nonzero(a[y] > 40)[0]
			if len(xs) < 6:
				continue
			runs = _row_runs(xs)
			if len(runs) >= 2:
				fw = runs[0][1] - runs[0][0] + 1
				gap = runs[1][0] - runs[0][1] - 1
				# Thin left afterimage separated from the real silhouette.
				if fw <= 22 and 3 <= gap <= 40:
					out[y, runs[0][0] : runs[0][1] + 1, 3] = 0
					xs = np.nonzero(out[y, :, 3] > 40)[0]
					if len(xs) < 6:
						continue
			x0 = int(xs[0])
			if x0 + 36 >= w:
				continue
			strip = out[y, x0 : x0 + 36, 3]
			if int(strip[0]) >= 160:
				valley = int(strip[3:18].min())
				rebuild = int(strip[14:34].max())
				if valley < 100 and rebuild > 180:
					cut = 3 + int(np.argmin(strip[3:18]))
					out[y, x0 : x0 + cut + 1, 3] = 0
	# Harden remaining left silhouette (no soft halo over grass).
	a = out[:, :, 3]
	for y in range(h):
		xs = np.nonzero(a[y] > 40)[0]
		if len(xs) == 0:
			continue
		x0 = int(xs[0])
		span = min(8, w - x0)
		edge = out[y, x0 : x0 + span, 3]
		out[y, x0 : x0 + span, 3] = np.where(edge > 40, 255, edge)
	return out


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


def harden_opaque(rgba: np.ndarray, keep: int = 40) -> np.ndarray:
	"""Binary alpha for the caster body — no soft ghost over grass during casts."""
	out = rgba.copy()
	out[:, :, 3] = np.where(out[:, :, 3] >= keep, 255, 0).astype(np.uint8)
	return out


def reinforce_cast_outline(rgba: np.ndarray, ink: tuple[int, int, int] = (18, 8, 10)) -> np.ndarray:
	"""Restore a crisp silhouette so cast bodies read as solid over grass.

	ACT stills lose ink to the black plate; without a dark rim the midtone cloak
	reads as translucent and the outline looks like it vanished mid-cast.
	"""
	out = rgba.copy()
	body = out[:, :, 3] >= 200
	if not body.any():
		return out
	ring = _dilate(body, 1) & ~body
	out[ring, 0] = ink[0]
	out[ring, 1] = ink[1]
	out[ring, 2] = ink[2]
	out[ring, 3] = 255
	# Crush kept fringe + outer body rim toward ink so soft AI edges stay readable.
	fringe = body & _dilate(~body, 2)
	mx = out[:, :, :3].max(axis=2)
	crush = fringe & (mx < 120)
	for c, v in enumerate(ink):
		channel = out[:, :, c]
		out[:, :, c] = np.where(crush, np.minimum(channel, np.uint8(v + 10)), channel)
	return out


def solid_cast_body(rgba: np.ndarray) -> np.ndarray:
	"""Fully opaque cast body with a readable dark outline."""
	return reinforce_cast_outline(harden_opaque(rgba))


def keep_largest_opaque(rgba: np.ndarray, min_a: int = 40) -> np.ndarray:
	"""Drop floating islands — leftover spell crumbs that read as sliding ghosts."""
	out = rgba.copy()
	vis = out[:, :, 3] >= min_a
	if not vis.any():
		return out
	comps = _components(vis, 1)
	if not comps:
		return out
	best = max(comps, key=len)
	keep = np.zeros(vis.shape, dtype=bool)
	_paint(keep, best)
	out[~keep, 3] = 0
	return out


def mage_spell_pixels(skill_id: str, fx: np.ndarray) -> np.ndarray:
	"""Keep only the bright spell mass so dark cape/hat ink cannot ride the FX grow."""
	out = fx.copy()
	r = out[:, :, 0].astype(np.int16)
	g = out[:, :, 1].astype(np.int16)
	b = out[:, :, 2].astype(np.int16)
	mx = np.maximum(np.maximum(r, g), b)
	mn = np.minimum(np.minimum(r, g), b)
	a = out[:, :, 3] > 0
	if skill_id == "SK_MAG_002":
		# Yellow/orange fire + white-hot cores. Dark red smoke matches the cloak.
		keep = ((r > 170) & (g > 70) & (r > b + 40) & (g > b + 15)) | (
			(mx > 220) & ((mx - mn) < 100) & (r > 150)
		)
	elif skill_id == "SK_MAG_003":
		keep = ((r > 150) & (g > 60) & (r > b + 30)) | ((mx > 210) & ((mx - mn) < 110))
	else:
		# Magenta / violet bolt for 마력탄.
		keep = ((b > 90) & (r > 60) & (b + 10 > g) & (r + b > g + 40)) | (
			(mx > 210) & ((mx - mn) < 90)
		)
	out[a & ~keep, 3] = 0
	return keep_largest_opaque(out)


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
	body_a = solid_cast_body(body_a)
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
	return _fit_with_box(frames)[0]


def _fit_with_box(frames: list[Image.Image]) -> tuple[list[Image.Image], tuple[int, int, float]]:
	"""Fitted frames plus the crop origin and resize factor that produced them."""
	union = np.zeros(frames[0].size[::-1], dtype=bool)
	arrays = [np.array(fr) for fr in frames]
	for arr in arrays:
		union |= arr[:, :, 3] > 8
	box = _bbox(np.where(union, 255, 0).astype(np.uint8))
	if box is None:
		return frames, (0, 0, 1.0)
	x0, y0, x1, y1 = box
	pad = 8
	x0 = max(0, x0 - pad)
	y0 = max(0, y0 - pad)
	x1 = min(frames[0].size[0], x1 + pad)
	y1 = min(frames[0].size[1], y1 + pad)
	cropped = [Image.fromarray(a[y0:y1, x0:x1]) for a in arrays]
	h = cropped[0].size[1]
	scale = 1.0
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
	return fitted, (x0, y0, scale)


def _largest_sprite(im: Image.Image) -> Image.Image:
	return _largest_sprite_box(im)[0]


def _largest_sprite_box(im: Image.Image) -> tuple[Image.Image, tuple[int, int]]:
	"""Drop the stray partial body baked into the right edge of some lord frames.

	Also returns where the kept sprite's top-left sat in the source sheet.
	"""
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
		return im, (0, 0)
	keep = np.zeros(alpha.shape, dtype=bool)
	for y, x in best:
		keep[y, x] = True
	arr[:, :, 3] = np.where(keep, arr[:, :, 3], 0)
	box = _bbox(arr[:, :, 3])
	if box is None:
		return im, (0, 0)
	x0, y0, x1, y1 = box
	return Image.fromarray(arr[y0:y1, x0:x1]), (x0, y0)


def _lord_sprite(index: int, scale: int = 3) -> Image.Image:
	im = _largest_sprite(Image.open(LORD_DIR / f"combat_{index:02d}.png").convert("RGBA"))
	arr = np.array(im)
	# Lead sheets are hardened to solid alpha; keep the cast body solid too.
	arr[:, :, 3] = np.where(arr[:, :, 3] >= 64, 255, 0).astype(np.uint8)
	im = Image.fromarray(arr)
	return im.resize((im.size[0] * scale, im.size[1] * scale), Image.NEAREST)


def _lord_foot(index: int, scale: int = 3) -> tuple[int, int]:
	"""The lord sheet's foot pivot inside the sprite `_lord_sprite` returns."""
	pivots = json.loads(PIVOTS.read_text(encoding="utf-8"))
	px, py = pivots["jobs"]["lord"]["pivot"]
	_im, (x0, y0) = _largest_sprite_box(Image.open(LORD_DIR / f"combat_{index:02d}.png").convert("RGBA"))
	return (int(px) - x0) * scale, (int(py) - y0) * scale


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


# Last-frame foot point and fit factor of each lord cast, filled by compose_lord.
LORD_FOOT: dict[str, tuple[float, float, float]] = {}


def compose_lord(kind: str) -> list[Image.Image]:
	canvas = (760, 460)
	foot = (0, 0)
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
		if i == FRAME_COUNT - 1:
			fx, fy = _lord_foot(poses[i])
			foot = (sx + fx, sy + fy)
	fitted, (x0, y0, scale) = _fit_with_box(frames)
	LORD_FOOT[kind] = ((foot[0] - x0) * scale, (foot[1] - y0) * scale, scale)
	return fitted


def _hsv(rgb: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
	r = rgb[:, :, 0].astype(np.int16)
	g = rgb[:, :, 1].astype(np.int16)
	b = rgb[:, :, 2].astype(np.int16)
	mx = rgb.max(axis=2).astype(np.int16)
	mn = rgb.min(axis=2).astype(np.int16)
	sat = (mx - mn) / np.maximum(mx, 1)
	d = np.maximum(mx - mn, 1).astype(np.float32)
	hue = np.zeros(mx.shape, np.float32)
	mr = mx == r
	mg = mx == g
	mb = mx == b
	hue[mr] = ((g - b)[mr] / d[mr]) % 6
	hue[mg] = ((b - r)[mg] / d[mg]) + 2
	hue[mb] = ((r - g)[mb] / d[mb]) + 4
	return r, g, b, mx, sat, hue / 6.0


def _components(mask: np.ndarray, min_n: int = 1) -> list[list[tuple[int, int]]]:
	seen = np.zeros(mask.shape, dtype=bool)
	found: list[list[tuple[int, int]]] = []
	h, w = mask.shape
	ys, xs = np.nonzero(mask)
	for y, x in zip(ys.tolist(), xs.tolist()):
		if seen[y, x]:
			continue
		stack = [(y, x)]
		seen[y, x] = True
		cells: list[tuple[int, int]] = []
		while stack:
			cy, cx = stack.pop()
			cells.append((cy, cx))
			for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
				if ny < 0 or nx < 0 or ny >= h or nx >= w:
					continue
				if seen[ny, nx] or not mask[ny, nx]:
					continue
				seen[ny, nx] = True
				stack.append((ny, nx))
		if len(cells) >= min_n:
			found.append(cells)
	return found


def _paint(mask: np.ndarray, cells: list[tuple[int, int]]) -> None:
	if not cells:
		return
	ys, xs = zip(*cells)
	mask[list(ys), list(xs)] = True


def _run_lengths(mask: np.ndarray, axis: int) -> np.ndarray:
	"""Length of the contiguous True run through each pixel along axis."""
	if axis == 1:
		work = mask
	else:
		work = mask.T
	h, w = work.shape
	lengths = np.zeros((h, w), dtype=np.int32)
	for y in range(h):
		row = work[y]
		if not row.any():
			continue
		padded = np.pad(row, (1, 1))
		starts = row & ~padded[:-2]
		ids = np.cumsum(starts)
		ids = np.where(row, ids, 0)
		counts = np.bincount(ids)
		lengths[y] = np.where(ids > 0, counts[ids], 0)
	return lengths if axis == 1 else lengths.T


def _mask_from_components(shape: tuple[int, int], comps: list, pred) -> np.ndarray:
	mask = np.zeros(shape, dtype=bool)
	for cells in comps:
		ys = np.fromiter((c[0] for c in cells), dtype=np.int32, count=len(cells))
		xs = np.fromiter((c[1] for c in cells), dtype=np.int32, count=len(cells))
		if pred(ys, xs):
			mask[ys, xs] = True
	return mask


def motion_effect_mask(skill_id: str, rgb: np.ndarray) -> np.ndarray:
	"""Pull the spell off the character so the cast can grow, travel, and fade."""
	r, g, b, mx, sat, hue = _hsv(rgb)
	vis = mx > 42
	h, w = vis.shape
	yy, xx = np.mgrid[0:h, 0:w]
	empty = np.zeros((h, w), dtype=bool)

	if skill_id == "SK_TNK_001":
		plate = vis & (mx < 105) & (xx > int(w * 0.45)) & (sat < 0.55)
		edge = int(np.percentile(xx[plate], 97)) if plate.any() else int(w * 0.74)
		burst = vis & (xx >= edge - 18) & (mx >= 90) & (r > b + 25) & (r > 70)
		return burst

	if skill_id == "SK_TNK_002":
		red = vis & (r > 60) & (g < 46) & (b < 55) & ((r - g) > 48)
		core = vis & ~red
		cys, cxs = np.nonzero(core)
		if len(cxs) < 30:
			return red
		cx = float(cxs.mean())
		cy = float(cys.mean())
		dist = np.hypot(xx - cx, yy - cy)
		rad = float(np.percentile(dist[core], 84))
		white = vis & (dist > rad * 1.12) & (mx > 200) & (sat < 0.38)
		return red | white

	if skill_id == "SK_TNK_003":
		# The wall is painted into the body. Zoom the whole still instead of peeling it.
		return empty

	if skill_id == "SK_DPS_001":
		cand = vis & (mx > 140) & (sat > 0.28) & (hue > 0.05) & (hue < 0.18) & (xx > int(w * 0.40))
		comps = _components(cand, 400)

		def keep_arc(ys: np.ndarray, xs: np.ndarray) -> bool:
			return float(xs.mean()) > w * 0.58 and len(xs) > 1200

		return _mask_from_components((h, w), comps, keep_arc)

	if skill_id == "SK_DPS_002":
		pale = vis & (mn_channel(rgb) > 55) & (mx > 80) & (sat < 0.55) & (xx < int(w * 0.70))
		thick = _run_lengths(pale, 0)
		wide = _run_lengths(pale, 1)
		return pale & (thick <= 5) & (wide >= 28)

	if skill_id == "SK_DPS_003":
		cand = vis & (mx > 155) & (sat > 0.2) & (hue > 0.05) & (hue < 0.18) & (xx > int(w * 0.56))
		comps = _components(cand, 40)

		def keep_beam(ys: np.ndarray, xs: np.ndarray) -> bool:
			return int(ys.max() - ys.min()) > 90 and float(xs.mean()) > w * 0.62

		return _mask_from_components((h, w), comps, keep_beam)

	if skill_id == "SK_HLR_001":
		green = vis & (hue > 0.18) & (hue < 0.52) & (sat > 0.12) & (mx > 28) & (g + 8 > r) & (g > b)
		# The crozier sits in a narrow column. Leave it on the body.
		staff_col = (xx > int(w * 0.50)) & (xx < int(w * 0.64))
		return green & ~staff_col

	if skill_id == "SK_HLR_002":
		# Loose sparkles only. The cleric, staff, and painted rays stay in one piece.
		comps = _components(vis, 12)
		return _mask_from_components(
			(h, w),
			comps,
			lambda ys, xs: 12 <= len(xs) <= 700 and int(ys.max() - ys.min()) < 70 and int(xs.max() - xs.min()) < 70,
		)

	if skill_id == "SK_HLR_003":
		return vis & (hue > 0.40) & (hue < 0.62) & (sat > 0.25)

	if skill_id in ("SK_MAG_001", "SK_MAG_002", "SK_MAG_003"):
		## Peel only the spell. Cape/hat rims must stay on the body — when they ride
		## along in the FX layer, grow/radial scales them into a sliding ghost.
		core = vis & (mx > 28) & (mx < 190) & (sat < 0.55)
		cys, cxs = np.nonzero(core)
		if len(cxs) < 30:
			return empty
		body_right = float(np.percentile(cxs, 88))
		# Cape/hat/cloth on the caster — keep even when warm red matches fire.
		capeish = vis & (xx <= body_right + 28) & (r > 90) & (g < 120) & (b < 130) & (r + 10 > g)
		body_keep = _dilate(core | capeish, 12) | (xx < body_right + 10)
		# Past the staff tip: peel the whole painted spell mass by connectivity,
		# not by hue alone (dark smoke / white cores otherwise stick to the body).
		hand = core & (xx > float(np.percentile(cxs, 72)))
		staff_tip = float(np.percentile(np.nonzero(hand)[1], 96)) if hand.any() else body_right
		cut = max(body_right + 36, staff_tip + 6)
		if skill_id == "SK_MAG_002":
			spell = vis & ~body_keep & (xx > cut)
		elif skill_id == "SK_MAG_003":
			spell = vis & ~body_keep & (xx > cut)
		else:
			spell = vis & ~body_keep & (xx > cut)
		comps = _components(spell, 80)

		def keep_spell(ys: np.ndarray, xs: np.ndarray) -> bool:
			return float(xs.min()) > cut - 4 and len(xs) >= 100

		return _mask_from_components((h, w), comps, keep_spell)

	return empty


def mn_channel(rgb: np.ndarray) -> np.ndarray:
	return rgb.min(axis=2).astype(np.int16)


def _anchor_mask(mask: np.ndarray, side: str) -> tuple[float, float]:
	ys, xs = np.nonzero(mask)
	h, w = mask.shape
	if len(xs) == 0:
		return w / 2, h / 2
	if side == "left":
		cut = np.quantile(xs, 0.1)
		sel = xs <= cut
	elif side == "bottom":
		cut = np.quantile(ys, 0.88)
		sel = ys >= cut
	else:
		sel = np.ones(len(xs), dtype=bool)
	return float(xs[sel].mean()), float(ys[sel].mean())


def _place_effect(
	fx_im: Image.Image,
	mask_p: np.ndarray,
	reveal_mode: str,
	reveal_t: float,
	scale: float,
	alpha: float,
	anchor: tuple[float, float],
	canvas: tuple[int, int],
	dx: int,
	dy: int,
) -> Image.Image | None:
	if alpha <= 0.02 or scale <= 0.02 or reveal_t <= 0.0:
		return None
	shown = reveal(mask_p, reveal_mode, reveal_t, anchor)
	if int(shown.sum()) < 8:
		return None
	fx = np.array(fx_im)
	fx[:, :, 3] = np.where(shown, fx[:, :, 3], 0)
	pic = Image.fromarray(fx)
	pic = scale_around(pic, scale, anchor, canvas)
	pic = with_alpha(pic, alpha)
	if dx or dy:
		shifted = Image.new("RGBA", canvas, (0, 0, 0, 0))
		shifted.paste(pic, (dx, dy), pic)
		return shifted
	return pic


def _dilate(mask: np.ndarray, rad: int) -> np.ndarray:
	acc = mask.copy()
	h, w = mask.shape
	for dy in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			if dx * dx + dy * dy > rad * rad:
				continue
			acc[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)] |= mask[
				max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)
			]
	return acc


def _ray_fan(base: Image.Image, ox: int, oy: int, length: float, alpha: float) -> None:
	if length < 6 or alpha <= 0.02:
		return
	arr = np.array(base)
	h, w = arr.shape[:2]
	col = np.array([255, 214, 96], np.float32) / 255.0
	for i in range(12):
		ang = -2.65 + i * (1.85 / 11)
		c = float(np.cos(ang))
		s = float(np.sin(ang))
		steps = int(length)
		for t in range(0, steps, 2):
			x = int(ox + c * t)
			y = int(oy + s * t)
			if x < 1 or y < 1 or x >= w - 1 or y >= h - 1:
				continue
			fade = alpha * (1.0 - t / steps) * (1.0 if i % 2 == 0 else 0.65)
			for oy2, ox2 in ((0, 0), (0, 1), (1, 0), (-1, 0)):
				yy = y + oy2
				xx = x + ox2
				src_a = fade * (1.0 if oy2 == 0 and ox2 == 0 else 0.45)
				dst_a = arr[yy, xx, 3].astype(np.float32) / 255.0
				out_a = src_a + dst_a * (1.0 - src_a)
				if out_a <= 0:
					continue
				for k in range(3):
					dst = arr[yy, xx, k].astype(np.float32) / 255.0
					arr[yy, xx, k] = (col[k] * src_a + dst * dst_a * (1.0 - src_a)) / out_a * 255
				arr[yy, xx, 3] = out_a * 255
	base.paste(Image.fromarray(arr))


def compose_zoom(src: Path) -> list[Image.Image]:
	"""Grow and plant the whole still. Used when the spell cannot be peeled off."""
	rgba = solid_cast_body(load_keyed_rgb(src))
	im = pad_image(Image.fromarray(rgba), 280)
	arr = np.array(im)
	ys, xs = np.nonzero(arr[:, :, 3] > 8)
	anchor = (float(xs.mean()), float(ys.mean()))
	wide, high = im.size
	scales = [0.32, 0.46, 0.6, 0.74, 0.88, 1.0, 1.12, 1.22, 1.06, 1.14, 1.04, 1.0]
	drops = [-60, -44, -28, -12, 2, 14, 28, 10, 0, 8, 0, 0]
	frames: list[Image.Image] = []
	for i in range(FRAME_COUNT):
		base = blank_like(high, wide)
		paste(base, scale_around(im, scales[i], anchor, (wide, high)), 0, drops[i])
		frames.append(base)
	return _fit(frames)


def compose_heal(src: Path) -> list[Image.Image]:
	"""Bring the green light in without cutting the crozier."""
	rgba = harden_opaque(load_keyed_rgb(src))
	rgb = rgba[:, :, :3]
	r, g, b, mx, sat, hue = _hsv(rgb)
	vis = mx > 42
	green = vis & (hue > 0.20) & (hue < 0.50) & (sat > 0.15) & (g + 6 > r) & (g > b)
	gold = vis & (hue < 0.17) & (sat > 0.22) & (r > 90) & (g > 40)
	hide = green & ~_dilate(gold, 8)
	pad = 80
	opens = [0.0, 0.15, 0.35, 0.55, 0.75, 0.92, 1.0, 1.0, 0.7, 0.4, 0.15, 0.0]
	lifts = [6, 2, 0, -4, -8, -12, -14, -8, -2, 0, 2, 4]
	frames: list[Image.Image] = []
	for i in range(FRAME_COUNT):
		layer = rgba.copy()
		layer[hide, 3] = (layer[hide, 3].astype(np.float32) * opens[i]).astype(np.uint8)
		im = pad_image(Image.fromarray(layer), pad)
		base = blank_like(im.size[1], im.size[0])
		paste(base, im, 0, lifts[i])
		frames.append(base)
	return _fit(frames)


def compose_blessing(src: Path) -> list[Image.Image]:
	"""Fade the light in around a staff that stays whole."""
	rgba = harden_opaque(load_keyed_rgb(src))
	h, w = rgba.shape[:2]
	yy, xx = np.mgrid[0:h, 0:w]
	vis = rgba[:, :, 3] > 0
	girl = (xx < int(w * 0.60)) & (yy > int(h * 0.16))
	hx, hy = w * 0.67, h * 0.16
	bx, by = w * 0.64, h * 0.72
	# Distance to the staff segment, so the crozier never gets clipped.
	vx, vy = bx - hx, by - hy
	seg = vx * vx + vy * vy
	t = np.clip(((xx - hx) * vx + (yy - hy) * vy) / seg, 0.0, 1.0)
	dist = np.hypot(xx - (hx + t * vx), yy - (hy + t * vy))
	pad = 160
	reach = [175, 200, 230, 270, 310, 350, 420, 360, 280, 220, 190, 175]
	fans = [0, 40, 90, 140, 190, 240, 280, 200, 120, 50, 16, 0]
	fan_a = [0.0, 0.5, 0.8, 1.0, 1.0, 1.0, 1.0, 0.55, 0.28, 0.1, 0.0, 0.0]
	lifts = [14, 4, -6, -16, -28, -36, -40, -22, -6, 2, 8, 12]
	frames: list[Image.Image] = []
	for i in range(FRAME_COUNT):
		layer = rgba.copy()
		hide = vis & ~girl & (dist > reach[i])
		layer[hide, 3] = 0
		im = pad_image(Image.fromarray(layer), pad)
		base = blank_like(im.size[1], im.size[0])
		paste(base, im, 0, lifts[i])
		_ray_fan(base, int(pad + hx), int(pad + hy + lifts[i]), fans[i], fan_a[i])
		frames.append(base)
	return _fit(frames)


def compose_motion(skill_id: str, src: Path) -> list[Image.Image]:
	"""Wind-up, strike, and fade. The spell leaves the body and changes size."""
	if skill_id == "SK_TNK_003":
		return compose_zoom(src)
	if skill_id == "SK_HLR_001":
		return compose_heal(src)
	if skill_id == "SK_HLR_002":
		return compose_blessing(src)
	rgba = load_keyed_rgb(src)
	mask = motion_effect_mask(skill_id, rgba[:, :, :3])
	if int(mask.sum()) < 40 and skill_id != "SK_HLR_002":
		mask = effect_mask(rgba)
	body_a = rgba.copy()
	fx_a = rgba.copy()
	body_a[mask, 3] = 0
	fx_a[~mask, 3] = 0
	body_a = solid_cast_body(body_a)
	pad = 460 if skill_id == "SK_DPS_002" else 400
	body = pad_image(Image.fromarray(body_a), pad)
	fx_im = pad_image(Image.fromarray(fx_a), pad)
	h, w = rgba.shape[:2]
	H, W = body.size[1], body.size[0]
	mask_p = np.zeros((H, W), dtype=bool)
	mask_p[pad:pad + h, pad:pad + w] = mask
	canvas = (W, H)

	def anchored(side: str, local: np.ndarray | None = None) -> tuple[float, float]:
		use = mask_p if local is None else local
		ax, ay = _anchor_mask(use, side)
		if local is None:
			return ax, ay
		return ax, ay

	frames: list[Image.Image] = []
	if skill_id == "SK_DPS_001":
		anchor = anchored("left")
		for i in range(FRAME_COUNT):
			step = i // 4
			local = i % 4
			base = blank_like(H, W)
			dx = -50 + step * 90 + [0, 28, 48, 36][local]
			dy = [12, -10, 4, 14][local]
			paste(base, body, dx, dy)
			yoff = [-130, 0, 110][step]
			pic = _place_effect(
				fx_im, mask_p, "sweep",
				[0.2, 0.6, 1.0, 1.0][local],
				[0.75, 1.05, 1.22, 1.3][local],
				[1.0, 1.0, 0.85, 0.0][local],
				anchor, canvas, 16 + local * 36, yoff,
			)
			if pic is not None:
				base.alpha_composite(pic)
			frames.append(base)
		return _fit(frames)

	# One spell layer. Early frames are the bare pose; the strike fills the picture.
	plans = {
		"SK_TNK_001": dict(
			side="left", reveal="radial",
			dx=[-90, -60, -20, 20, 70, 120, 150, 80, 20, -10, 0, 0],
			dy=[10, 8, 4, 0, -8, -14, -8, 6, 10, 6, 2, 0],
			sc=[0.0, 0.18, 0.4, 0.65, 0.9, 1.15, 1.4, 1.55, 1.25, 0.9, 0.5, 0.2],
			al=[0.0, 0.55, 0.9, 1.0, 1.0, 1.0, 1.0, 0.85, 0.55, 0.3, 0.15, 0.0],
			rv=[0.0, 0.35, 0.6, 0.85, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
			fx=([0, 0, 10, 24, 40, 70, 110, 150, 190, 220, 250, 280], [0, 0, -4, -8, -6, 0, 6, 10, 14, 16, 18, 20]),
		),
		"SK_TNK_002": dict(
			side="center", reveal="ring",
			dx=[-30, -10, 20, 50, 90, 120, 80, 30, 0, -16, 0, 8],
			dy=[16, 10, 4, -4, -16, -22, -10, 0, 8, 6, 2, 0],
			sc=[0.0, 0.28, 0.42, 0.58, 0.78, 1.0, 1.2, 1.38, 1.55, 1.4, 1.2, 0.95],
			al=[0.0, 0.75, 1.0, 1.0, 1.0, 1.0, 1.0, 0.8, 0.55, 0.35, 0.18, 0.0],
			rv=[0.0, 0.22, 0.4, 0.58, 0.78, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
			fx=([0] * 12, [0] * 12),
		),
		"SK_TNK_003": dict(
			side="center", reveal="radial",
			dx=[0] * 12,
			dy=[22, 16, 10, 4, 0, -10, -14, -8, 0, 2, 0, 4],
			sc=[0.0, 0.22, 0.38, 0.55, 0.72, 0.9, 1.05, 1.18, 1.04, 1.16, 1.02, 0.94],
			al=[0.0, 0.6, 0.85, 1.0, 1.0, 1.0, 1.0, 1.0, 0.8, 1.0, 0.75, 0.55],
			rv=[0.0, 0.4, 0.6, 0.8, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
			fx=([0] * 12, [0] * 12),
		),
		"SK_DPS_002": dict(
			side="left", reveal="sweep",
			dx=[-260, -180, -80, 20, 120, 220, 320, 400, 360, 300, 270, 250],
			dy=[8, 4, 0, -6, -10, -8, -2, 4, 8, 6, 4, 2],
			sc=[0.0, 0.4, 0.7, 1.0, 1.15, 1.25, 1.3, 1.2, 1.0, 0.7, 0.35, 0.0],
			al=[0.0, 0.45, 0.75, 1.0, 1.0, 1.0, 1.0, 0.75, 0.45, 0.22, 0.08, 0.0],
			rv=[0.0, 0.35, 0.6, 0.85, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
			fx=([0] * 12, [0] * 12),
		),
		"SK_DPS_003": dict(
			side="bottom", reveal="rise",
			dx=[-40, -16, 10, 36, 60, 40, 16, 0, 0, 0, 0, 0],
			dy=[12, 8, 2, -4, -10, -6, 0, 4, 2, 0, 0, 0],
			sc=[0.0, 0.2, 0.4, 0.65, 0.9, 1.15, 1.4, 1.55, 1.15, 0.7, 0.3, 0.0],
			al=[0.0, 0.65, 0.9, 1.0, 1.0, 1.0, 1.0, 0.8, 0.45, 0.2, 0.08, 0.0],
			rv=[0.0, 0.25, 0.45, 0.7, 0.9, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
			fx=([0, 4, 8, 10, 8, 4, 0, 0, 0, 0, 0, 0], [0] * 12),
		),
		"SK_HLR_001": dict(
			side="left", reveal="radial",
			dx=[0] * 12,
			dy=[8, 6, 2, 0, -4, -10, -14, -10, -4, 0, 2, 4],
			sc=[1.0] * 12,
			al=[0.0, 0.55, 0.85, 1.0, 1.0, 1.0, 1.0, 1.0, 0.7, 0.9, 0.4, 0.12],
			rv=[0.0, 0.4, 0.65, 0.85, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
			fx=([0, 6, 14, 22, 28, 36, 48, 60, 78, 96, 110, 120], [-4, -8, -12, -10, -6, 0, 6, 12, 18, 22, 26, 30]),
		),
		"SK_HLR_002": dict(
			side="center", reveal="radial",
			dx=[0] * 12,
			dy=[24, 12, 0, -14, -30, -44, -52, -36, -14, 0, 10, 16],
			sc=[0.0, 0.4, 0.7, 0.9, 1.05, 1.15, 1.2, 1.15, 0.9, 0.55, 0.25, 0.0],
			al=[0.0, 0.8, 1.0, 1.0, 1.0, 1.0, 1.0, 0.75, 0.4, 0.2, 0.08, 0.0],
			rv=[0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
			fx=([0] * 12, [0] * 12),
			fan=([0, 40, 80, 120, 160, 200, 230, 190, 120, 60, 20, 0],
				[0, 0.55, 0.8, 1.0, 1.0, 1.0, 1.0, 0.65, 0.35, 0.15, 0.05, 0]),
		),
		"SK_HLR_003": dict(
			side="left", reveal="radial",
			dx=[-16, -8, 0, 10, 22, 16, 6, 0, 0, 0, 0, 0],
			dy=[6, 4, 2, 0, -4, -2, 0, 2, 0, 0, 0, 0],
			sc=[0.0, 0.1, 0.22, 0.4, 0.6, 0.82, 1.05, 1.22, 1.08, 1.24, 1.12, 1.0],
			al=[0.0, 0.5, 0.8, 1.0, 1.0, 1.0, 1.0, 1.0, 0.82, 1.0, 0.9, 0.8],
			rv=[0.0, 0.35, 0.55, 0.75, 0.9, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
			fx=([0] * 12, [0] * 12),
		),
	}
	plan = plans[skill_id]
	anchor = anchored(plan["side"])
	if skill_id == "SK_HLR_002":
		anchor = (pad + w * 0.66, pad + h * 0.2)
	for i in range(FRAME_COUNT):
		base = blank_like(H, W)
		dx, dy = int(plan["dx"][i]), int(plan["dy"][i])
		paste(base, body, dx, dy)
		fx_dx, fx_dy = int(plan["fx"][0][i]), int(plan["fx"][1][i])
		pic = _place_effect(
			fx_im, mask_p, plan["reveal"], plan["rv"][i], plan["sc"][i], plan["al"][i],
			anchor, canvas, fx_dx, fx_dy,
		)
		if pic is not None:
			base.alpha_composite(pic)
		if "fan" in plan:
			_ray_fan(
				base,
				int(anchor[0] + dx),
				int(anchor[1] + dy),
				plan["fan"][0][i],
				plan["fan"][1][i],
			)
		frames.append(base)
	return _fit(frames)


def _disc_rgba(arr: np.ndarray, cx: float, cy: float, rad: float, rgb: tuple[int, int, int], alpha: float) -> None:
	"""Opaque-friendly disc painter for procedural mage spells."""
	if rad < 1.0 or alpha <= 0.02:
		return
	h, w = arr.shape[:2]
	r = int(np.ceil(rad))
	x0, x1 = max(0, int(cx) - r - 1), min(w, int(cx) + r + 2)
	y0, y1 = max(0, int(cy) - r - 1), min(h, int(cy) + r + 2)
	if x0 >= x1 or y0 >= y1:
		return
	yy, xx = np.mgrid[y0:y1, x0:x1]
	mask = (xx - cx) ** 2 + (yy - cy) ** 2 <= rad * rad
	if not mask.any():
		return
	src_a = np.clip(alpha, 0.0, 1.0)
	dst = arr[y0:y1, x0:x1]
	da = dst[:, :, 3].astype(np.float32) / 255.0
	out_a = src_a + da * (1.0 - src_a)
	for c, v in enumerate(rgb):
		ch = dst[:, :, c].astype(np.float32)
		blended = (v * src_a + ch * da * (1.0 - src_a)) / np.maximum(out_a, 1e-6)
		dst[:, :, c] = np.where(mask, blended, ch).astype(np.uint8)
	dst[:, :, 3] = np.where(mask, np.clip(out_a * 255.0, 0, 255), dst[:, :, 3]).astype(np.uint8)


def _draw_mage_bolt(
	arr: np.ndarray,
	i: int,
	ox: float,
	oy: float,
	core: tuple[int, int, int],
	hot: tuple[int, int, int],
) -> None:
	"""Traveling bolt/fireball drawn from scratch — never peels cape/hat pixels."""
	travel = [0.0, 0.05, 0.12, 0.24, 0.40, 0.58, 0.76, 0.9, 1.0, 1.0, 1.0, 1.0][i]
	alpha = [0.0, 0.55, 0.85, 1.0, 1.0, 1.0, 1.0, 0.85, 0.45, 0.18, 0.0, 0.0][i]
	radius = [0, 14, 22, 30, 38, 46, 50, 40, 24, 12, 0, 0][i]
	if alpha <= 0.02 or radius <= 0:
		return
	x = ox + 320 * travel
	y = oy + 6 * travel
	# Soft trail — pure spell colors only.
	for k, trail in enumerate((0.35, 0.22, 0.12)):
		_disc_rgba(arr, x - 34 * (k + 1), y, radius * (0.75 - 0.12 * k), core, alpha * trail)
	_disc_rgba(arr, x, y, radius + 20, core, alpha * 0.30)
	_disc_rgba(arr, x, y, radius, hot, alpha)
	_disc_rgba(arr, x, y, max(4, radius * 0.35), (255, 255, 255), alpha * 0.85)


def compose_mage(skill_id: str, src: Path) -> list[Image.Image]:
	"""Pin the caster body; draw the spell procedurally so no cape/hat can slide."""
	rgba = clean_right_rim_ghost(clean_left_rim_ghost(load_keyed_rgb(src)))
	mask = motion_effect_mask(skill_id, rgba[:, :, :3])
	body_a = rgba.copy()
	if int(mask.sum()) >= 80:
		body_a[mask, 3] = 0
	yy, xx = np.mgrid[0:rgba.shape[0], 0:rgba.shape[1]]
	# Measure the body AFTER peeling spell mass so ice/fire midtones cannot push cut right.
	mx0 = body_a[:, :, :3].max(axis=2).astype(np.int16)
	mn0 = body_a[:, :, :3].min(axis=2).astype(np.int16)
	sat0 = (mx0 - mn0) / np.maximum(mx0, 1)
	core0 = (body_a[:, :, 3] > 0) & (mx0 > 28) & (mx0 < 190) & (sat0 < 0.55)
	cxs0 = np.nonzero(core0)[1]
	body_right = float(np.percentile(cxs0, 88)) if len(cxs0) else 0.0
	hand0 = core0 & (xx > float(np.percentile(cxs0, 72))) if len(cxs0) else core0
	staff_tip = float(np.percentile(np.nonzero(hand0)[1], 96)) if hand0.any() else body_right
	cut = max(body_right + 28, staff_tip + 4)
	# Strip every painted spell pixel past the staff — body only.
	body_a[(xx > cut) & (body_a[:, :, 3] > 0), 3] = 0
	# Bright spell orbs glued to the tip only — never `body_right-10` (eats cloak fire).
	mx_b = body_a[:, :, :3].max(axis=2).astype(np.int16)
	mn_b = body_a[:, :, :3].min(axis=2).astype(np.int16)
	sat_b = (mx_b - mn_b) / np.maximum(mx_b, 1)
	orb = (
		(body_a[:, :, 3] > 0)
		& (xx > staff_tip - 8)
		& (
			((mx_b > 210) & (sat_b > 0.22))
			| ((body_a[:, :, 2] > 170) & (body_a[:, :, 1] > 140) & (mx_b > 190))  # ice
			| ((body_a[:, :, 0] > 210) & (body_a[:, :, 1] > 130) & (body_a[:, :, 2] < 100))  # fire
		)
	)
	body_a[orb, 3] = 0
	# Left-rim only here. Right-rim after peel severs waist cape gaps → keep_largest
	# drops the legs (hat/cape floating over grass). Far-right ghosts already cut above.
	body_a = keep_largest_opaque(clean_left_rim_ghost(body_a))
	body_a = solid_cast_body(body_a)
	body_a = keep_largest_opaque(body_a)
	# Staff tip on the cleaned body (hand / wand end).
	bys, bxs = np.nonzero(body_a[:, :, 3] > 16)
	tip_x = float(bxs.max()) if len(bxs) else float(cut)
	hand_band = body_a[:, :, 3] > 16
	hand_band[:, : max(0, int(tip_x) - 80)] = False
	tip_y = float(np.nonzero(hand_band)[0].mean()) if hand_band.any() else float(bys.mean() if len(bys) else 0)
	pad_x = 80
	body = pad_image(Image.fromarray(body_a), pad_x)
	# Widen canvas for bolt travel (≈320px + radius).
	bw, bh = body.size
	canvas_w = bw + 400
	base_body = Image.new("RGBA", (canvas_w, bh), (0, 0, 0, 0))
	base_body.paste(body, (0, 0), body)
	ox = tip_x + pad_x
	oy = tip_y + pad_x  # pad_image pads both axes with pad_x
	if skill_id == "SK_MAG_002":
		core, hot = (255, 112, 24), (255, 236, 180)
	elif skill_id == "SK_MAG_003":
		core, hot = (88, 220, 255), (230, 252, 255)
	else:
		core, hot = (176, 72, 255), (236, 214, 255)
	frames: list[Image.Image] = []
	for i in range(FRAME_COUNT):
		frame = base_body.copy()
		arr = np.array(frame)
		_draw_mage_bolt(arr, i, ox, oy, core, hot)
		frames.append(Image.fromarray(arr))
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
	"SK_MAG_001": "mage",
	"SK_MAG_002": "mage",
	"SK_MAG_003": "mage",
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


# Standing height (hair or hat top to sole) of each lead sheet's idle frame, in sheet px.
SHEET_BODY = {"TNK": 82, "DPS": 83, "HLR": 83, "MAG": 89}

# Painted casts are fitted to the frame, so each still shows the character at its own
# size. Measured on the last frame, where the spell has faded:
# (standing height of the drawn character, pivot x, sole y) in frame px.
# That point sits on the combat sheet's pivot, so the hunt can draw the cast at the
# combat sprite's size and hand back to the idle sprite without a jump. Pivot x is
# where the head lines up with the idle sheet's head, not the midpoint of the feet.
# SK_TNK_002 is a deep crouch drawn at SK_TNK_001's size, so it reuses that height.
CAST_BODY = {
	"SK_TNK_001": (206, 235, 298),
	"SK_TNK_002": (206, 300, 292),
	"SK_TNK_003": (208, 227, 305),
	"SK_DPS_001": (193, 234, 305),
	"SK_DPS_002": (286, 620, 328),
	"SK_DPS_003": (245, 200, 348),
	"SK_HLR_001": (255, 151, 352),
	"SK_HLR_002": (197, 132, 345),
	"SK_HLR_003": (265, 157, 323),
	# Pivot x = planted foot band (keeps the caster from sliding when the spell grows).
	"SK_MAG_001": (331, 194, 336),
	"SK_MAG_002": (326, 189, 332),
	"SK_MAG_003": (322, 195, 331),
}

# First frame the hunt plays. SK_TNK_003 grows the whole still from 32%; on the field
# that reads as the tank shrinking, so combat starts once it is full size.
COMBAT_FROM = {"SK_TNK_003": 5}


def cast_fit(skill_id: str, size: tuple[int, int]) -> dict:
	"""Scale (frame px → combat sheet px) and foot anchor for the hunt overlay."""
	w, h = size
	if skill_id in LORD_SKILLS:
		fx, fy, fit = LORD_FOOT[LORD_SKILLS[skill_id]]
		scale = 1.0 / (3.0 * fit)
	else:
		body, fx, fy = CAST_BODY[skill_id]
		scale = SHEET_BODY[skill_id[3:6]] / body
	meta = {
		"anchor": [round(fx / w, 4), round(fy / h, 4)],
		"scale": round(scale, 4),
	}
	if skill_id in COMBAT_FROM:
		meta["combat_from"] = COMBAT_FROM[skill_id]
	return meta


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
		**({"hit_frames": HIT_FRAMES[skill_id]} if skill_id in HIT_FRAMES else {}),
		**cast_fit(skill_id, frames[0].size),
	}


def refresh_meta() -> None:
	"""Rewrite anchor / scale in the manifest without touching the frame PNGs."""
	doc = json.loads(MANIFEST.read_text(encoding="utf-8"))
	for skill_id, row in doc["skills"].items():
		if skill_id in LORD_SKILLS:
			size = compose_lord(LORD_SKILLS[skill_id])[0].size
		else:
			size = Image.open(OUT_DIR / skill_id / row["frames"][-1]).size
		row.pop("combat_from", None)
		row.update(cast_fit(skill_id, size))
		print(skill_id, size, row["anchor"], row["scale"])
	MANIFEST.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
	print("wrote", MANIFEST)


MOTION_SKILLS = {
	"SK_TNK_001", "SK_TNK_002", "SK_TNK_003",
	"SK_DPS_001", "SK_DPS_002", "SK_DPS_003",
	"SK_HLR_001", "SK_HLR_002", "SK_HLR_003",
}

MAGE_SKILLS = {"SK_MAG_001", "SK_MAG_002", "SK_MAG_003"}


def main(only: list[str] | None = None) -> None:
	OUT_DIR.mkdir(parents=True, exist_ok=True)
	skills = {}
	prior = json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}
	if only:
		skills = dict(prior.get("skills", {}))
	for skill_id, mode in JOB_SKILLS.items():
		if only and skill_id not in only:
			continue
		src = ACT_DIR / f"{skill_id}_ACT.png"
		if skill_id in MAGE_SKILLS:
			frames = compose_mage(skill_id, src)
			mode = "mage"
		elif skill_id in MOTION_SKILLS:
			frames = compose_motion(skill_id, src)
			mode = "motion"
		else:
			frames = compose_from_still(src, mode)
		skills[skill_id] = save_skill(skill_id, frames)
		print(skill_id, frames[0].size, mode)
	for skill_id, kind in LORD_SKILLS.items():
		if only and skill_id not in only:
			continue
		frames = compose_lord(kind)
		skills[skill_id] = save_skill(skill_id, frames)
		print(skill_id, frames[0].size, kind)
	manifest = {
		"fps": FPS,
		"frame_count": FRAME_COUNT,
		"loop": False,
		"skills": skills,
	}
	# Bench casts are written by build_member_skill_frames.py; keep them.
	if "members" in prior:
		manifest["members"] = prior["members"]
	MANIFEST.parent.mkdir(parents=True, exist_ok=True)
	MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
	print("wrote", MANIFEST)


if __name__ == "__main__":
	import sys
	if sys.argv[1:] == ["--meta"]:
		refresh_meta()
	else:
		main(sys.argv[1:] or None)
