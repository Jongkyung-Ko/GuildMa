#!/usr/bin/env python3
"""Paint the hunt impact effects (assets/sprites/vfx/hunt_*/frame_XX.png). Original work.

python3 tools/build_hit_vfx.py
192 px frames drawn at half size in the game, pointing right: the game turns them along the blow.
Shapes are flat bands with hard steps (white core, two tones, dark rim), to sit with the painted sprites.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

OUT = Path("assets/sprites/vfx")
SIZE, SS, FRAMES = 192, 3, 6
N = SIZE * SS
axis = (np.arange(N) + 0.5) / SS - SIZE / 2
X, Y = np.meshgrid(axis, axis)
R, A = np.hypot(X, Y), np.arctan2(Y, X)

GOLD = [(70, 30, 8), (236, 138, 24), (255, 214, 84), (255, 252, 226)]
STEEL = [(26, 34, 66), (104, 146, 214), (190, 220, 250), (255, 255, 255)]
BLOOD = [(58, 8, 14), (186, 34, 34), (255, 128, 88), (255, 240, 220)]
EARTH = [(62, 28, 8), (226, 104, 22), (255, 190, 60), (255, 248, 214)]
FIRE = [(74, 14, 4), (230, 74, 14), (255, 174, 44), (255, 250, 206)]
ARCANE = [(38, 10, 74), (142, 62, 226), (210, 148, 255), (255, 244, 255)]
ICE = [(10, 40, 84), (54, 148, 226), (150, 226, 255), (248, 255, 255)]
WOOD = [(40, 28, 18), (186, 150, 84), (250, 236, 186), (255, 255, 250)]
HOLY = [(120, 92, 30), (236, 200, 96), (255, 244, 190), (255, 255, 250)]


def paint(height, palette, alpha=1.0):
    """height: 0 outside, rising to 1 in the core. Hard steps pick the tone."""
    img = np.zeros((N, N, 4))
    for level, colour in zip((0.0, 0.16, 0.42, 0.70), palette):
        on = height > level
        img[on, :3] = colour
        img[on, 3] = 255 * alpha
    return img


def over(a, b):
    mask = b[..., 3:] > 0
    return np.where(mask, b, a)


def crescent(t, radius, width, start, sweep, centre=(0.0, 0.0), squash=1.0, slide=0.9):
    """Blade trail. It sweeps in, then thins out from its tail. slide: how far the tail catches up."""
    x, y = X - centre[0], (Y - centre[1]) / squash
    r, a = np.hypot(x, y), np.arctan2(y, x)
    head = start + sweep * min(1.0, 0.45 + t * 1.5)
    tail = start + sweep * max(0.0, (t - 0.25) / 0.75) * slide
    along = ((a - tail) * np.sign(sweep)) % (2 * np.pi) / max(abs(head - tail), 1e-3)
    body = np.where((along > 0) & (along < 1), np.sin(np.pi * np.clip(along, 0, 1) ** 1.6), 0)
    w = width * body * (1.0 - 0.55 * t)
    edge = radius - r  # Zero on the outer, sharp side.
    return np.where((w > 0.6) & (edge > 0) & (edge < w), 1 - np.abs(edge / np.maximum(w, 1e-3) - 0.34) / 0.66, 0)


def spikes(t, rng, count, inner, outer, width, lean=0.0, spread=np.pi):
    """Rays flying outward. lean pushes them along the blow (to the right)."""
    out = np.zeros((N, N))
    for i in range(count):
        ang = -spread + 2 * spread * (i + rng.uniform(0.2, 0.8)) / count
        reach = outer * rng.uniform(0.6, 1.0) * (1 + lean * np.cos(ang))
        grow = 1 - (1 - min(1, t * 1.9 + 0.35)) ** 2
        r1 = reach * grow
        r0 = inner + (r1 - inner) * max(0.0, (t - 0.2) / 0.8) ** 0.8
        if r1 - r0 < 2:
            continue
        along = (X * np.cos(ang) + Y * np.sin(ang) - r0) / (r1 - r0)
        side = np.abs(-X * np.sin(ang) + Y * np.cos(ang))
        w = width * rng.uniform(0.7, 1.2) * np.clip(1 - along, 0, 1) * np.clip(along * 6 + 0.25, 0, 1) * (1 - 0.5 * t)
        out = np.maximum(out, np.where((along > 0) & (along < 1) & (side < w), 1 - side / np.maximum(w, 1e-3), 0))
    return out


def ring(t, rng, r0, r1, width, squash=1.0):
    """Shock front: full at first, then torn into arcs and gone early."""
    r = np.hypot(X, Y / squash)
    k = min(1.0, t / 0.72)
    radius = r0 + (r1 - r0) * (1 - (1 - k) ** 2)
    tear = sum(np.sin(n * A + rng.uniform(0, 6.28)) for n in (3, 5, 7)) / 3
    w = width * (1 - k) * np.clip(1.15 - 1.5 * k + 0.9 * tear, 0, 1)
    return np.where(w > 0.5, np.clip(1 - np.abs(r - radius) / np.maximum(w, 1e-3), 0, 1), 0)


def cloud(rng, scale):
    """Soft noise in 0..1 with lumps of about `scale` px and finer grain on top."""
    out = np.zeros((N, N))
    for k, w in ((1, 1.0), (0.5, 0.55), (0.25, 0.3)):
        g = gaussian_filter(rng.standard_normal((N, N)), scale * k * SS / 2.5, mode="wrap")
        out += w * g / g.std()
    lo, hi = np.percentile(out, [2, 98])
    return np.clip((out - lo) / (hi - lo), 0, 1)


def blend(field, palette, alpha):
    """Smooth tones from rim to white core, for fire and light. alpha: 0..1 per pixel."""
    stops = np.array([0.0, 0.34, 0.66, 1.0])
    f = np.clip(field, 0, 1)
    img = np.zeros((N, N, 4))
    for c in range(3):
        img[..., c] = np.interp(f, stops, [p[c] for p in palette])
    img[..., 3] = 255 * np.clip(alpha, 0, 1)
    return img


def lay(a, b):
    """b over a with soft edges."""
    k, m = b[..., 3:] / 255, a[..., 3:] / 255
    alpha = k + m * (1 - k)
    rgb = (b[..., :3] * k + a[..., :3] * m * (1 - k)) / np.maximum(alpha, 1e-6)
    return np.concatenate([rgb, alpha * 255], axis=2)


def flames(t, rng, radius, palette):
    """Burning burst: licks of flame open outward while the middle burns out first."""
    grain = cloud(rng, 15)
    licks = cloud(rng, 26)
    # Sampling the noise further in as time goes on makes the lumps travel outward.
    k = 1 / (1 + 0.9 * t)
    ix = np.clip(((X * k + SIZE / 2) * SS).astype(int), 0, N - 1)
    iy = np.clip(((Y * k + SIZE / 2) * SS).astype(int), 0, N - 1)
    grain, licks = grain[iy, ix], licks[iy, ix]
    edge = radius * (0.5 + 0.5 * (1 - (1 - min(1, t * 1.5)) ** 2)) * (0.62 + 0.62 * licks)
    fall = 1 - R / np.maximum(edge, 1)
    hollow = np.clip((t - 0.22) * 2.1, 0, 1.3) * np.exp(-(R / (radius * 0.62)) ** 2)
    heat = fall * 1.35 + (grain - 0.5) * (0.5 + 1.1 * t) - hollow - 0.55 * max(0, t - 0.35)
    return blend(heat * (1.25 - 0.45 * t), palette, np.clip(heat * 5, 0, 1) * np.clip((94 - R) / 14, 0, 1) * (1 - t) ** 0.35 * 0.95)


def flash(t, radius, palette):
    """First light: a soft white core that is gone after two pictures."""
    k = max(0.0, 1 - t / 0.34)
    glow = np.exp(-(R / (radius * (0.55 + 0.6 * t))) ** 2)
    return blend(0.35 + glow, palette, glow * k * 0.95)


def chips(t, rng, count, reach, size):
    out = np.zeros((N, N))
    for _ in range(count):
        ang, far = rng.uniform(-np.pi, np.pi), rng.uniform(0.5, 1) * reach
        d = far * (1 - (1 - min(1, t * 1.3 + 0.1)) ** 2)
        cx, cy = np.cos(ang) * d, np.sin(ang) * d + 26 * t * t
        s = size * rng.uniform(0.6, 1.2) * (1 - t)
        if s > 0.8:
            out = np.maximum(out, np.clip(1 - (np.abs(X - cx) + np.abs(Y - cy)) / s, 0, 1))
    return out


def star(t, long, short, thick):
    """Four-pointed glint for criticals."""
    k = (0.55 + 0.45 * min(1, t * 3)) * (1 - max(0, t - 0.25) / 0.75) ** 0.7
    c, s = np.cos(0.35), np.sin(0.35)
    x, y = X * c + Y * s, -X * s + Y * c
    a = 1 - (np.abs(x) / (long * k + 1)) ** 0.62 - (np.abs(y) / (thick * k + 1)) ** 0.62
    b = 1 - (np.abs(y) / (short * k + 1)) ** 0.62 - (np.abs(x) / (thick * k + 1)) ** 0.62
    return np.clip(np.maximum(a, b) * 1.5, 0, 1)


def stab(t, rng):  # DPS: two quick crossing cuts.
    img = paint(crescent(t, 84, 24, -1.25, 2.3, (-58, -14), 0.8), STEEL)
    if t > 0.1:
        img = over(img, paint(crescent(max(0, t - 0.16) / 0.84, 84, 22, 1.25, -2.3, (-58, 14), 0.8), STEEL))
    return over(img, paint(spikes(t, rng, 7, 4, 60, 5.2, 0.45), STEEL))


def blade(t, rng):  # Lord: one broad sword cut.
    img = paint(crescent(t, 92, 40, -1.45, 2.8, (-56, 0), 0.92), GOLD)
    return over(img, paint(spikes(t, rng, 8, 6, 66, 6.0, 0.5), GOLD))


def smash(t, rng):  # Tank: hammer shock.
    img = paint(ring(t, rng, 22, 84, 15, 0.78), EARTH)
    img = over(img, paint(spikes(t, rng, 11, 6, 86, 13, 0.15), EARTH))
    return over(img, paint(chips(t, rng, 10, 80, 9), EARTH))


def claw(t, rng):  # Monsters: three rakes.
    img = np.zeros((N, N, 4))
    for i, off in enumerate((-22, 0, 22)):
        late = max(0.0, t - 0.06 * i) / (1 - 0.06 * i)
        img = over(img, paint(crescent(late, 92, 17 * (1 - late) ** 0.6, -0.95, 1.8, (-84 + abs(off) * -0.2 + off * 0.9, off * 0.5), 0.85, 0.45), BLOOD))
    return img


def pierce(t, rng):  # Arrow: a narrow burst along the flight.
    img = paint(spikes(t, rng, 9, 4, 66, 7.5, 0.55), WOOD)
    return over(img, paint(chips(t, rng, 7, 52, 7), WOOD))


def burst(palette):
    def draw(t, rng):
        img = np.zeros((N, N, 4))
        if t > 0.05:
            img = paint(ring(t, rng, 26, 84, 7), palette, 0.8)
            img = lay(img, flames(t, rng, 78, palette))
        img = lay(img, flash(t, 34, palette))
        if t < 0.3:
            img = over(img, paint(spikes(t, rng, 10, 3, 66, 8, 0.1), palette))
        return over(img, paint(chips(t, rng, 9, 84, 5), palette)) if t > 0.15 else img
    return draw


def light(t, rng):  # Healer: a small bloom of holy light.
    img = lay(np.zeros((N, N, 4)), flash(t * 0.6, 30, HOLY))
    img = over(img, paint(spikes(t, rng, 8, 5, 62, 5.5, 0.0), HOLY))
    return over(img, paint(chips(t, rng, 7, 60, 6), HOLY))


def frost(t, rng):  # Ice: shards instead of flame.
    img = paint(ring(t, rng, 20, 80, 10), ICE)
    return over(over(img, paint(spikes(t, rng, 9, 4, 84, 14, 0.1), ICE)), paint(chips(t, rng, 10, 80, 10), ICE))


def glint(t, rng):  # Laid over any hit that is critical.
    return paint(star(t, 94, 76, 22), GOLD)


KINDS = {"stab": stab, "blade": blade, "smash": smash, "claw": claw, "pierce": pierce,
         "fire": burst(FIRE), "arcane": burst(ARCANE), "ice": frost, "light": light, "crit": glint}


def main():
    for name, draw in KINDS.items():
        folder = OUT / f"hunt_{name}"
        folder.mkdir(parents=True, exist_ok=True)
        for i in range(FRAMES):
            big = draw(i / (FRAMES - 1) * 0.92, np.random.default_rng(sum(map(ord, name))))
            # Premultiplied shrink keeps the rim clean.
            a = big[..., 3:] / 255
            cells = np.concatenate([big[..., :3] * a, a], axis=2).reshape(SIZE, SS, SIZE, SS, 4).mean((1, 3))
            rgb = cells[..., :3] / np.maximum(cells[..., 3:], 1e-6)
            out = np.concatenate([rgb, cells[..., 3:] * 255], axis=2)
            Image.fromarray(np.round(np.clip(out, 0, 255)).astype(np.uint8)).save(folder / f"frame_{i:02d}.png", optimize=True)


if __name__ == "__main__":
    main()
