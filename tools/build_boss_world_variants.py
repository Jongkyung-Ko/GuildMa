#!/usr/bin/env python3
"""Build the elf and orc versions of the nine field bosses from the human art.

    python3 tools/build_boss_world_variants.py [--boss fenrir] [--world elf]

Reads   assets/sprites/monsters/bosses/<id>/**.png            (never written)
Writes  assets/sprites/monsters/bosses/<id>/{elf,orc}/**.png  (same file names)

Needs Pillow and numpy. Output is deterministic: every random draw is seeded by boss and
world, so all frames of one boss share the same aura texture, motes and embers.

The body is drawn at ART_SCALE about PIVOT to leave canvas room for horns and aura.
SpriteFactory.WORLD_BOSS_DISPLAY_SCALE enlarges it again in combat. PIVOT is the actor
origin used by boss_actor.gd, so both scales share one fixed point.
"""
from __future__ import annotations

import argparse
import math
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from boss_world_variant_anchors import ANCHORS

ROOT = Path(__file__).resolve().parent.parent / "assets/sprites/monsters/bosses"
SIZE = 512
ART_SCALE = 0.94
PIVOT = (256.0, 486.4)
SS = 3  # supersampling for painted parts

WORLDS = {
    "elf": {
        "metal": ["#07130f", "#24433c", "#6f978b", "#c6dcd4", "#fbfffd"],
        "accent": ["#03140d", "#0c4a30", "#1f9a60", "#7fe3a6", "#effff2"],
        "outline": "#02100b",
        "rim": "#58ffb0",
        "eye": "#5dffb4",
        "eye_core": "#f4fffa",
    },
    "orc": {
        "metal": ["#0d0605", "#3a2320", "#7a5a52", "#b59a90", "#f3e2d6"],
        "accent": ["#150303", "#5a0f0b", "#ab2a18", "#ec7440", "#ffe3b4"],
        "outline": "#0d0302",
        "rim": "#ff5a22",
        "eye": "#ff4a12",
        "eye_core": "#fff0b8",
    },
}

# sat: saturation range that moves a pixel from "metal" to "accent".
# horn/spike: length in px. eye: glow radius. rune: glyph height.
LOOK = {
    "fenrir": {"sat": (0.42, 0.72), "horn": 74, "spread": 24, "spike": 58, "eye": 7, "rune": 20, "runes": 2},
    "malkav": {"sat": (0.35, 0.65), "horn": 58, "spread": 14, "spike": 46, "cluster": False, "eye": 4, "rune": 15, "runes": 4, "orc_swap": True},
    "malachi": {"sat": (0.45, 0.75), "horn": 62, "spread": 13, "spike": 60, "eye": 4.5, "rune": 15, "runes": 4},
    "gorgon": {"sat": (0.55, 0.85), "horn": 74, "spread": 32, "spike": 64, "eye": 6, "rune": 20, "runes": 3},
    "lilith": {"sat": (0.30, 0.60), "horn": 58, "spread": 14, "spike": 46, "cluster": False, "eye": 3.5, "rune": 13, "runes": 3},
    "bone_golem": {"sat": (0.30, 0.60), "horn": 66, "spread": 15, "spike": 66, "eye": 5.5, "rune": 17, "runes": 2},
    "behemoth": {"sat": (0.42, 0.66), "horn": 58, "spread": 18, "spike": 60, "eye": 6, "rune": 22, "runes": 2},
    "vorak": {"sat": (0.30, 0.55), "horn": 70, "spread": 15, "spike": 60, "eye": 4.5, "rune": 16, "runes": 3},
    "morgana": {"sat": (0.45, 0.75), "horn": 62, "spread": 15, "spike": 58, "eye": 5.5, "rune": 18, "runes": 4},
}

# The aura dies with the boss.
LIFE = {"death_00": 1.0, "death_01": 0.8, "death_02": 0.55, "death_03": 0.3}

# Angular glyph strokes in a 0..1 box.
GLYPHS = [
    [((0.5, 0), (0.5, 1)), ((0.5, 0.1), (0.95, 0.35)), ((0.5, 0.4), (0.95, 0.65))],
    [((0.5, 0), (0.5, 1)), ((0.5, 0.45), (0.05, 0.1)), ((0.5, 0.45), (0.95, 0.1))],
    [((0.5, 0), (0.95, 0.4)), ((0.95, 0.4), (0.5, 0.8)), ((0.5, 0.8), (0.05, 0.4)), ((0.05, 0.4), (0.5, 0)), ((0.3, 0.62), (0.05, 1)), ((0.7, 0.62), (0.95, 1))],
    [((0.15, 0), (0.15, 1)), ((0.15, 0), (0.85, 0.5)), ((0.85, 0.5), (0.15, 1))],
]


def rgb(h: str) -> np.ndarray:
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255.0


def smooth(a: float, b: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ramp(stops: list[str], x: np.ndarray) -> np.ndarray:
    cols = np.stack([rgb(s) for s in stops])
    pos = np.linspace(0, 1, len(stops))
    return np.stack([np.interp(x, pos, cols[:, c]) for c in range(3)], -1).astype(np.float32)


def to_img(mask: np.ndarray) -> Image.Image:
    return Image.fromarray((np.clip(mask, 0, 1) * 255).astype(np.uint8), "L")


def to_arr(img: Image.Image) -> np.ndarray:
    return np.asarray(img, np.float32) / 255.0


def blur(mask: np.ndarray, r: float) -> np.ndarray:
    return to_arr(to_img(mask).filter(ImageFilter.GaussianBlur(r)))


def shift(mask: np.ndarray, dy: int) -> np.ndarray:
    """Move up by dy pixels."""
    out = np.zeros_like(mask)
    out[: SIZE - dy] = mask[dy:]
    return out


def noise(rng: np.random.Generator, cells: int) -> np.ndarray:
    """Vertically tileable value noise, so it can scroll with the frame index."""
    g = rng.random((cells, cells)).astype(np.float32)
    g = np.pad(g, 2, mode="wrap")
    step = SIZE / cells
    big = Image.fromarray(g, "F").resize((int(step * (cells + 4)),) * 2, Image.BICUBIC)
    o = int(step * 2)
    return np.asarray(big, np.float32)[o:o + SIZE, o:o + SIZE]


def over(dst: np.ndarray, color: np.ndarray, alpha: np.ndarray) -> None:
    """Composite straight colour + alpha onto a premultiplied RGBA buffer."""
    a = np.clip(alpha, 0, 1)[..., None]
    dst[..., :3] = color * a + dst[..., :3] * (1 - a)
    dst[..., 3:] = a + dst[..., 3:] * (1 - a)


def place(x: float, y: float) -> tuple[float, float]:
    return PIVOT[0] + (x - PIVOT[0]) * ART_SCALE, PIVOT[1] + (y - PIVOT[1]) * ART_SCALE


def load_body(boss: str, key: str, path: Path) -> tuple[np.ndarray, np.ndarray]:
    """Original frame, cleaned of cut-out specks and moved to the shared pivot."""
    im = Image.open(path).convert("RGBA")
    arr = np.asarray(im, np.float32) / 255.0
    col, a = arr[..., :3], arr[..., 3].copy()
    if boss == "fenrir" and key in ("attack_02", "hit_01"):
        # Leftover white cut-out background between the legs.
        yy, xx = np.mgrid[0:SIZE, 0:SIZE]
        box = ((yy > 295) & (yy < 440) & (xx > 95) & (xx < 365)) if key == "attack_02" else ((yy > 270) & (yy < 360) & (xx > 68) & (xx < 116))
        white = (col.min(-1) > 0.84) & (col.max(-1) - col.min(-1) < 0.07) & box
        fat = to_arr(to_img(white.astype(np.float32)).filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(11))) > 0.5
        a[fat & (col.min(-1) > 0.7)] = 0.0
    core = to_img(a).filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.MaxFilter(5))
    a = a * (to_arr(core) > 0.12)
    pre = np.dstack([col * a[..., None], a])
    inv = 1.0 / ART_SCALE
    coef = (inv, 0, PIVOT[0] * (1 - inv), 0, inv, PIVOT[1] * (1 - inv))
    ch = [np.asarray(Image.fromarray(pre[..., i], "F").transform((SIZE, SIZE), Image.AFFINE, coef, Image.BICUBIC)) for i in range(4)]
    a = np.clip(ch[3], 0, 1)
    col = np.clip(np.stack(ch[:3], -1) / np.maximum(a, 1e-3)[..., None], 0, 1)
    return col, a


def grade(col: np.ndarray, look: dict, world: str) -> np.ndarray:
    w = WORLDS[world]
    lum = col @ np.array([0.30, 0.59, 0.11], np.float32)
    mx, mn = col.max(-1), col.min(-1)
    sat = (mx - mn) / np.maximum(mx, 0.08)
    tone = np.clip(lum + 0.10 * np.sin((lum - 0.5) * math.pi) + 0.03, 0, 1)
    lo, hi = look["sat"]
    if world == "orc" and not look.get("orc_swap"):
        lo, hi = lo - 0.12, hi - 0.08  # orc art carries more red than elf art carries green
    k = smooth(lo, hi, sat) * smooth(0.04, 0.16, lum)
    if world == "orc" and look.get("orc_swap"):
        k = 1 - k  # an already red boss turns to ash, its armour to crimson
    k = k[..., None]
    mapped = ramp(w["metal"], tone) * (1 - k) + ramp(w["accent"], tone) * k
    return mapped * 0.88 + col * 0.12


def curve(base, ang: float, bend: float, length: float, n: int = 40):
    """Centre line starting along ang (deg, 0 = up) and turning by bend."""
    x, y = base
    pts = [(x, y)]
    for i in range(n):
        a = math.radians(ang + bend * (i / n))
        x += math.sin(a) * length / n
        y -= math.cos(a) * length / n
        pts.append((x, y))
    return pts


def paint_horn(rgbimg: Image.Image, alpha: Image.Image, base, ang, bend, length, width) -> None:
    """Ridged ash-coloured horn with a dark outline, lit from the upper left, hot at the tip."""
    dc, da = ImageDraw.Draw(rgbimg), ImageDraw.Draw(alpha)
    pts = curve(base, ang, bend, length)
    n = len(pts) - 1

    def dot(d, p, r, fill):
        d.ellipse([(p[0] - r) * SS, (p[1] - r) * SS, (p[0] + r) * SS, (p[1] + r) * SS], fill=fill)

    def rad(t):
        return width * 0.5 * (1 - t) ** 0.95 + 0.2

    for i, p in enumerate(pts):
        r = rad(i / n) + 1.8 * (1 - 0.6 * i / n)
        dot(da, p, r, 255)
        dot(dc, p, r, (16, 6, 4))
    dark, mid = np.array([84, 60, 52]), np.array([172, 140, 120])
    light, hot = np.array([246, 224, 196]), np.array([255, 112, 40])
    for i, p in enumerate(pts):
        t = i / n
        ridge = 0.74 + 0.26 * abs(math.sin(t * math.pi * 7))
        heat = max(0.0, (t - 0.72) / 0.28)
        r = rad(t)
        for c, rr, off in ((dark, 1.0, 0.0), (mid, 0.70, 0.22), (light, 0.30, 0.42)):
            q = (p[0] - r * off, p[1] - r * off * 0.6)
            cc = c * ridge * (1 - heat) + hot * heat * (0.55 + 0.45 * (1 - rr))
            dot(dc, q, r * rr, tuple(int(v) for v in np.clip(cc, 0, 255)))


def horn_layer(boss: str, anchor) -> tuple[np.ndarray, np.ndarray]:
    look = LOOK[boss]
    _, head, spikes, _ = anchor
    col = Image.new("RGB", (SIZE * SS,) * 2)
    alpha = Image.new("L", (SIZE * SS,) * 2)
    for x, y, ang in spikes:
        s = look["spike"]
        rx, ry = math.cos(math.radians(ang)), math.sin(math.radians(ang))
        side = 1 if ang >= 0 else -1
        trio = ((-15, -20, 0.62), (15, 20, 0.70), (0, 0, 1.0))
        for off, da, k in trio if look.get("cluster", True) else trio[2:]:
            b = place(x + rx * off, y + ry * off)
            # Start inside the body so the root is always covered.
            a = math.radians(ang)
            b = (b[0] - math.sin(a) * 12, b[1] + math.cos(a) * 12)
            paint_horn(col, alpha, b, ang + da, -side * 14, s * k + 12, 17 * k + 3)
    if head is not None:
        x, y, tilt = head
        a = math.radians(tilt)
        for side in (-1, 1):
            b = place(x + side * look["spread"] * math.cos(a), y + side * look["spread"] * math.sin(a))
            paint_horn(col, alpha, b, tilt + side * 68, -side * 88, look["horn"] * 1.25, 17)
    down = (SIZE, SIZE)
    return to_arr(col.resize(down, Image.LANCZOS)), to_arr(alpha.resize(down, Image.LANCZOS))


def rune_mask(boss: str, anchor) -> np.ndarray:
    look = LOOK[boss]
    img = Image.new("L", (SIZE * SS,) * 2)
    chest = anchor[3]
    if chest is None:
        return to_arr(img.resize((SIZE, SIZE)))
    d = ImageDraw.Draw(img)
    h = look["rune"]
    for i in range(look["runes"]):
        x, y = place(chest[0], chest[1] + i * h * 1.55)
        k = h * (1.0 if i == 0 else 0.82)
        for p, q in GLYPHS[(i + len(boss)) % len(GLYPHS)]:
            line = [((x + (u - 0.5) * k * 0.72) * SS, (y + (v - 0.5) * k) * SS) for u, v in (p, q)]
            d.line(line, fill=255, width=int(2.0 * SS))
    return to_arr(img.resize((SIZE, SIZE), Image.LANCZOS))


def ground_ring(foot: float) -> np.ndarray:
    """Elf rune circle under the feet."""
    img = Image.new("L", (SIZE * SS,) * 2)
    d = ImageDraw.Draw(img)
    cx, cy = PIVOT[0], foot - 8
    for rx, wid in ((214, 2.4), (178, 1.4)):
        ry = rx * 0.165
        d.ellipse([(cx - rx) * SS, (cy - ry) * SS, (cx + rx) * SS, (cy + ry) * SS], outline=255, width=int(wid * SS))
    for i in range(18):
        t = 2 * math.pi * i / 18
        gx, gy = cx + 196 * math.cos(t), cy + 196 * 0.165 * math.sin(t)
        for p, q in GLYPHS[i % len(GLYPHS)]:
            d.line([((gx + (u - 0.5) * 13) * SS, (gy + (v - 0.5) * 8) * SS) for u, v in (p, q)], fill=230, width=int(1.3 * SS))
    return to_arr(img.resize((SIZE, SIZE), Image.LANCZOS))


def sparks(rng: np.random.Generator, n: int, box, phase: int, rise: float) -> tuple[np.ndarray, np.ndarray]:
    """Fixed motes that climb a little with every frame."""
    img = Image.new("L", (SIZE * SS,) * 2)
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = box
    for _ in range(n):
        x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
        r, v = rng.uniform(1.0, 2.6), rng.uniform(0.6, 1.4)
        y = y - phase * rise * v
        x = x + 3 * math.sin(phase * 0.9 + x)
        d.ellipse([(x - r) * SS, (y - r * 1.25) * SS, (x + r) * SS, (y + r * 1.25) * SS], fill=int(rng.uniform(150, 255)))
    m = to_arr(img.resize((SIZE, SIZE), Image.LANCZOS))
    return m, blur(m, 4)


def border_fade() -> np.ndarray:
    e = np.minimum(np.arange(SIZE), np.arange(SIZE)[::-1]).astype(np.float32)
    f = smooth(0, 26, e)
    return np.minimum(f[None, :], f[:, None])


def build(boss: str, world: str, key: str, src: Path, dst: Path) -> None:
    look, w, anchor = LOOK[boss], WORLDS[world], ANCHORS[boss][key]
    phase = 0 if key == "idle" else int(key[-2:])
    life = LIFE.get(key, 1.0)
    rng = np.random.default_rng(zlib.crc32(f"{boss}/{world}".encode()))
    n1, n2 = noise(rng, 7), noise(rng, 16)
    tex = np.roll(n1 * 0.6 + n2 * 0.4, -phase * 14, axis=0)
    fade = border_fade()

    col, a = load_body(boss, key, src)
    solid = np.nonzero((a > 0.5).sum(1) > 6)[0]
    foot = float(solid.max()) if len(solid) else 440.0
    body = grade(col, look, world)

    hcol, halpha = (None, np.zeros_like(a)) if world == "elf" else horn_layer(boss, anchor)
    shape = np.maximum(a, halpha)
    out = np.zeros((SIZE, SIZE, 4), np.float32)

    # Aura behind the body.
    if world == "elf":
        ring = ground_ring(foot)
        over(out, rgb("#1fae6c"), blur(ring, 5) * 0.75 * life * fade)
        over(out, rgb("#b9ffdc"), ring * 0.62 * life * fade)
        soft = blur(np.maximum(shape, shift(shape, 10)), 15)
        over(out, rgb("#1c9c63"), soft * (0.30 + 0.55 * tex) * 0.80 * life * fade)
    else:
        lift = np.maximum(shift(shape, 14), 0.7 * shift(shape, 34))
        smoke = blur(lift, 16) * smooth(0.36, 0.72, tex)
        over(out, rgb("#2a211f"), smoke * 0.85 * life * fade)
        heat = blur(shape, 12) * (0.35 + 0.65 * tex)
        over(out, rgb("#9c230c"), heat * 0.62 * life * fade)

    # Thin rim light, then a thick dark outline.
    firm = to_arr(to_img(shape).filter(ImageFilter.MedianFilter(5)))
    firm = np.minimum(firm * 1.4, 1.0)
    over(out, rgb(w["rim"]), blur(to_arr(to_img(firm).filter(ImageFilter.MaxFilter(9))), 2.2) * 0.62 * life)
    over(out, rgb(w["outline"]), blur(to_arr(to_img(firm).filter(ImageFilter.MaxFilter(5))), 0.7))

    if hcol is not None:
        over(out, hcol, halpha)
        # Contact shadow where a horn leaves the body.
        over(out, rgb(w["outline"]), blur(a, 4) * halpha * 0.45)

    # Darken the cut-out fringe of the original so the outline reads clean.
    inner = to_arr(to_img(a).filter(ImageFilter.MinFilter(3)))
    edge = np.clip(a - inner, 0, 1)[..., None]
    body = body * (1 - edge * 0.72)
    # Under-lighting from the aura.
    yy = np.linspace(0, 1, SIZE, dtype=np.float32)[:, None]
    under = smooth(0.45, 1.0, yy) * (1 - blur(a, 9)) * 0.55 * life
    body = body + under[..., None] * rgb(w["rim"])
    over(out, np.clip(body, 0, 1), a)

    if world == "elf":
        rune = rune_mask(boss, anchor) * inner
        over(out, rgb("#0c5a38"), blur(rune, 3.2) * 1.5 * a * max(life, 0.5))
        over(out, rgb("#3dffa2"), np.clip(blur(rune, 1.4) * 1.3, 0, 1) * a * max(life, 0.4))
        over(out, rgb("#f0fff6"), rune * 0.92 * max(life, 0.35))

    # Glowing eyes.
    yy2, xx2 = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    for ex, ey in anchor[0]:
        x, y = place(ex, ey)
        d = np.hypot((xx2 - x), (yy2 - y) * 1.35)
        r = look["eye"]
        power = 0.25 + 0.75 * life
        over(out, rgb(w["eye"]), np.exp(-(d / (r * 2.1)) ** 2) * 0.78 * power)
        over(out, rgb(w["eye_core"]), np.exp(-(d / (r * 0.62)) ** 2) * power)

    # Motes / embers in front.
    if world == "elf":
        core, glow = sparks(rng, 22, (50, 130, 462, 450), phase, 7)
        over(out, rgb("#3dffa2"), glow * 0.8 * life * fade)
        over(out, rgb("#e9fff3"), core * 0.85 * life * fade)
    else:
        core, glow = sparks(rng, 40, (50, 90, 462, 460), phase, 11)
        over(out, rgb("#ff4a10"), glow * 0.95 * life * fade)
        over(out, rgb("#ffd27a"), core * 0.95 * life * fade)

    alpha = np.clip(out[..., 3], 0, 1)
    alpha[alpha < 0.012] = 0
    rgbout = np.where(alpha[..., None] > 0, out[..., :3] / np.maximum(alpha, 1e-3)[..., None], 0)
    img = np.dstack([np.clip(rgbout, 0, 1), alpha])
    dst.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGBA").save(dst, optimize=True)


def seed_import(png: Path) -> None:
    """New files only: import as lossy WebP 0.75 so 242 frames stay light in the web download."""
    cfg = png.with_name(png.name + ".import")
    if not cfg.exists():
        cfg.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=1\ncompress/lossy_quality=0.75\n')


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--boss", choices=sorted(ANCHORS))
    ap.add_argument("--world", choices=sorted(WORLDS))
    ap.add_argument("--frame", help="only this frame, e.g. idle or attack_02")
    ap.add_argument("--out", type=Path, default=ROOT, help="write elsewhere for a preview")
    args = ap.parse_args()
    in_repo = args.out.resolve() == ROOT
    count = 0
    for boss in [args.boss] if args.boss else ANCHORS:
        src_root = ROOT / boss
        frames = [src_root / "idle.png"] + sorted(p for d in ("walk", "attack", "skill", "hit", "death") for p in (src_root / d).glob("*.png"))
        missing = {p.stem for p in frames} ^ set(ANCHORS[boss])
        if missing:
            raise SystemExit(f"{boss}: anchors and frames differ: {sorted(missing)}")
        for world in [args.world] if args.world else WORLDS:
            for src in frames:
                if args.frame and src.stem != args.frame:
                    continue
                dst = args.out / boss / world / src.relative_to(src_root)
                build(boss, world, src.stem, src, dst)
                if in_repo:
                    seed_import(dst)
                count += 1
    print(f"wrote {count} frames")


if __name__ == "__main__":
    main()
