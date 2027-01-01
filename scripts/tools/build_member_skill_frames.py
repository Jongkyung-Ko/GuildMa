#!/usr/bin/env python3
"""Twelve-frame skill casts for the bench members.

The five leads already have painted casts. The other twelve only have an
eight-frame combat strip, so each cast keeps that character and draws a
skill effect that grows, travels, and fades across twelve frames.

Output:
  assets/sprites/skills/frames/members/<sprite>/<skill_id>/frame_XX.png
  data/skills/skill_frames.json  ->  "members"
"""

from __future__ import annotations

import json
import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
DRAFTS = ROOT / "assets" / "sprites" / "characters" / "motion_drafts"
OUT = ROOT / "assets" / "sprites" / "skills" / "frames" / "members"
MANIFEST = ROOT / "data" / "skills" / "skill_frames.json"

SCALE = 3
FRAME_COUNT = 12
FPS = 12
IMPACT = 7
HIT_FRAMES = {"SK_DPS_001": [2, 6, 10]}  # One drawn slash per hit.

MEMBERS = [
    ("tank_bram", "tank", "브람"),
    ("tank_hilda", "tank", "힐다"),
    ("tank_orin", "tank", "오린"),
    ("dps_nera", "dps", "네라"),
    ("dps_voss", "dps", "보스"),
    ("dps_soren", "dps", "소렌"),
    ("healer_mira", "healer", "미라"),
    ("healer_lune", "healer", "루네"),
    ("healer_theo", "healer", "테오"),
    ("mage_ysolde", "mage", "이솔데"),
    ("mage_quill", "mage", "퀼"),
    ("mage_nia", "mage", "니아"),
]

JOB_SKILLS = {
    "tank": ["SK_TNK_001", "SK_TNK_002", "SK_TNK_003"],
    "dps": ["SK_DPS_001", "SK_DPS_002", "SK_DPS_003"],
    "healer": ["SK_HLR_001", "SK_HLR_002", "SK_HLR_003"],
    "mage": ["SK_MAG_001", "SK_MAG_002", "SK_MAG_003"],
}

SKILL_NAMES = {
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

# Preferred combat indices. Frames with a baked projectile are skipped.
POSES = {
    "SK_TNK_001": [1, 2, 3, 4, 5, 5, 4, 3, 2, 1, 0, 0],
    "SK_TNK_002": [2, 3, 4, 5, 6, 7, 7, 6, 5, 4, 3, 2],
    "SK_TNK_003": [0, 1, 0, 1, 2, 1, 0, 1, 0, 1, 0, 0],
    "SK_DPS_001": [3, 4, 5, 6, 4, 5, 6, 7, 5, 6, 7, 4],
    "SK_DPS_002": [4, 5, 6, 7, 7, 6, 5, 4, 4, 5, 4, 4],
    "SK_DPS_003": [4, 5, 6, 7, 6, 5, 4, 4, 3, 3, 2, 2],
    "SK_HLR_001": [2, 3, 4, 4, 5, 4, 3, 2, 2, 3, 4, 2],
    "SK_HLR_002": [2, 3, 4, 4, 5, 4, 4, 3, 2, 2, 3, 2],
    "SK_HLR_003": [0, 1, 2, 3, 4, 4, 3, 2, 1, 0, 0, 0],
    "SK_MAG_001": [0, 1, 2, 2, 3, 2, 1, 0, 0, 1, 2, 0],
    "SK_MAG_002": [0, 2, 3, 4, 4, 3, 2, 1, 0, 0, 1, 0],
    "SK_MAG_003": [1, 2, 3, 4, 4, 3, 2, 1, 0, 0, 1, 0],
}

GOLD = (255, 208, 64)
GOLD_HOT = (255, 246, 210)
RED = (226, 36, 32)
GREEN = (64, 220, 96)
GREEN_HOT = (214, 255, 220)
CYAN = (88, 220, 255)
CYAN_HOT = (230, 252, 255)
PURPLE = (176, 72, 255)
PURPLE_HOT = (236, 214, 255)
ORANGE = (255, 112, 24)
ORANGE_HOT = (255, 236, 180)
WHITE = (255, 255, 255)


def _env(i: int) -> float:
    """Wind-up to the impact frame, then a fade."""
    table = [0.0, 0.14, 0.32, 0.52, 0.74, 0.92, 1.0, 1.0, 0.62, 0.32, 0.1, 0.0]
    return table[i]


def _components(mask: np.ndarray) -> list[int]:
    h, w = mask.shape
    seen = np.zeros_like(mask, dtype=bool)
    sizes: list[int] = []
    ys, xs = np.nonzero(mask)
    for y, x in zip(ys.tolist(), xs.tolist()):
        if seen[y, x]:
            continue
        q: deque[tuple[int, int]] = deque([(y, x)])
        seen[y, x] = True
        n = 0
        while q:
            cy, cx = q.pop()
            n += 1
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = cy + dy, cx + dx
                if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True
                    q.append((ny, nx))
        sizes.append(n)
    sizes.sort(reverse=True)
    return sizes


def clean_indices(folder: Path) -> list[int]:
    """Combat frames whose extra blobs are small enough to be the body."""
    good: list[int] = []
    for i in range(8):
        arr = np.array(Image.open(folder / f"combat_{i:02d}.png").convert("RGBA"))
        sizes = _components(arr[:, :, 3] > 16)
        extra = sizes[1] if len(sizes) > 1 else 0
        # Anything larger is a baked projectile. Keep it out so the drawn cast is the only effect.
        if extra < 20:
            good.append(i)
    # One clean pose is enough. Falling back to every frame would flash a baked projectile.
    if not good:
        good = [0]
    return good


def _row_runs(xs: np.ndarray) -> list[tuple[int, int]]:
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
    r, g, b = int(rgb[0]), int(rgb[1]), int(rgb[2])
    mx = max(r, g, b)
    if r > 170 and g > 90 and r > b + 35 and g > b + 10:
        return False
    if mx > 220 and abs(r - g) < 40 and abs(g - b) < 40:
        return False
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
    """Drop thin far-right afterimages only (past 92nd %ile of opaque X)."""
    out = rgba.copy()
    op0 = out[:, :, 3] > 40
    if not op0.any():
        return out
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


def drop_small_islands(rgba: np.ndarray, min_a: int = 40, max_drop: int = 400) -> np.ndarray:
    """Drop tiny floating crumbs only — never discard a large second body piece."""
    out = rgba.copy()
    mask = out[:, :, 3] >= min_a
    if not mask.any():
        return out
    h, w = mask.shape
    seen = np.zeros_like(mask, dtype=bool)
    comps: list[list[tuple[int, int]]] = []
    ys, xs = np.nonzero(mask)
    for y, x in zip(ys.tolist(), xs.tolist()):
        if seen[y, x]:
            continue
        q: deque[tuple[int, int]] = deque([(y, x)])
        seen[y, x] = True
        cells: list[tuple[int, int]] = []
        while q:
            cy, cx = q.pop()
            cells.append((cy, cx))
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = cy + dy, cx + dx
                if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True
                    q.append((ny, nx))
        comps.append(cells)
    comps.sort(key=len, reverse=True)
    keep = np.zeros_like(mask, dtype=bool)
    for i, cells in enumerate(comps):
        # Always keep the largest; keep other pieces unless they are tiny crumbs.
        if i == 0 or len(cells) > max_drop:
            for y, x in cells:
                keep[y, x] = True
    out[~keep, 3] = 0
    return out


def load_sprite(folder: Path, index: int) -> np.ndarray:
    im = Image.open(folder / f"combat_{index:02d}.png").convert("RGBA")
    arr = np.array(im)
    # Cast body must be fully opaque — soft draft alpha reads as translucency in hunt.
    arr[:, :, 3] = np.where(arr[:, :, 3] >= 40, 255, 0).astype(np.uint8)
    # Far-right ghost slivers only; do not keep_largest (can drop legs if rim splits).
    arr = drop_small_islands(clean_right_rim_ghost(arr))
    ys, xs = np.nonzero(arr[:, :, 3] > 16)
    crop = Image.fromarray(arr).crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    w, h = crop.size
    return np.array(crop.resize((w * SCALE, h * SCALE), Image.Resampling.NEAREST))


def _pick(clean: list[int], want: int) -> int:
    if want in clean:
        return want
    return min(clean, key=lambda c: (abs(c - want), c))


def _blit(dst: np.ndarray, src: np.ndarray, left: int, top: int) -> None:
    sh, sw = src.shape[:2]
    dh, dw = dst.shape[:2]
    x0, y0 = max(0, left), max(0, top)
    x1, y1 = min(dw, left + sw), min(dh, top + sh)
    if x0 >= x1 or y0 >= y1:
        return
    sx0, sy0 = x0 - left, y0 - top
    patch = src[sy0 : sy0 + (y1 - y0), sx0 : sx0 + (x1 - x0)].astype(np.float32)
    base = dst[y0:y1, x0:x1].astype(np.float32)
    a = patch[:, :, 3:4] / 255.0
    ba = base[:, :, 3:4] / 255.0
    out_a = a + ba * (1.0 - a)
    safe = np.maximum(out_a, 1e-4)
    base[:, :, :3] = (patch[:, :, :3] * a + base[:, :, :3] * ba * (1.0 - a)) / safe
    base[:, :, 3:4] = out_a * 255.0
    dst[y0:y1, x0:x1] = np.clip(base, 0, 255).astype(np.uint8)


def _region(arr: np.ndarray, cx: float, cy: float, rx: float, ry: float):
    h, w = arr.shape[:2]
    x0 = max(0, int(cx - rx - 2))
    x1 = min(w, int(cx + rx + 3))
    y0 = max(0, int(cy - ry - 2))
    y1 = min(h, int(cy + ry + 3))
    if x0 >= x1 or y0 >= y1:
        return None
    yy, xx = np.ogrid[y0:y1, x0:x1]
    return x0, y0, x1, y1, xx, yy


def _paint_mask(arr: np.ndarray, x0, y0, x1, y1, mask: np.ndarray, rgb, alpha: float) -> None:
    if alpha <= 0.01 or mask is None or not np.any(mask):
        return
    a = mask.astype(np.float32) * float(alpha)
    a = a[:, :, None]
    base = arr[y0:y1, x0:x1].astype(np.float32)
    ba = base[:, :, 3:4] / 255.0
    out_a = a + ba * (1.0 - a)
    safe = np.maximum(out_a, 1e-4)
    color = np.array(rgb, dtype=np.float32)
    base[:, :, :3] = (color * a + base[:, :, :3] * ba * (1.0 - a)) / safe
    base[:, :, 3:4] = out_a * 255.0
    arr[y0:y1, x0:x1] = np.clip(base, 0, 255).astype(np.uint8)


def disc(arr, cx, cy, r, rgb, alpha) -> None:
    r = float(r)
    if r < 1.0:
        return
    got = _region(arr, cx, cy, r, r)
    if got is None:
        return
    x0, y0, x1, y1, xx, yy = got
    mask = (xx - cx) ** 2 + (yy - cy) ** 2 <= r * r
    _paint_mask(arr, x0, y0, x1, y1, mask, rgb, alpha)


def ring(arr, cx, cy, r, thick, rgb, alpha) -> None:
    r = float(r)
    inner = max(0.0, r - thick)
    got = _region(arr, cx, cy, r, r)
    if got is None:
        return
    x0, y0, x1, y1, xx, yy = got
    d2 = (xx - cx) ** 2 + (yy - cy) ** 2
    mask = (d2 <= r * r) & (d2 >= inner * inner)
    _paint_mask(arr, x0, y0, x1, y1, mask, rgb, alpha)


def ellipse_ring(arr, cx, cy, rx, ry, thick, rgb, alpha) -> None:
    rx, ry = float(rx), float(ry)
    if rx < 2 or ry < 2:
        return
    got = _region(arr, cx, cy, rx, ry)
    if got is None:
        return
    x0, y0, x1, y1, xx, yy = got
    nx = (xx - cx) / rx
    ny = (yy - cy) / ry
    outer = nx ** 2 + ny ** 2 <= 1.0
    irx = max(rx - thick, 1.0)
    iry = max(ry - thick, 1.0)
    ix = (xx - cx) / irx
    iy = (yy - cy) / iry
    inner = ix ** 2 + iy ** 2 <= 1.0
    _paint_mask(arr, x0, y0, x1, y1, outer & ~inner, rgb, alpha)


def diamond(arr, cx, cy, r, rgb, alpha) -> None:
    r = float(r)
    if r < 1.0:
        return
    got = _region(arr, cx, cy, r, r)
    if got is None:
        return
    x0, y0, x1, y1, xx, yy = got
    mask = np.abs(xx - cx) + np.abs(yy - cy) <= r
    _paint_mask(arr, x0, y0, x1, y1, mask, rgb, alpha)


def hbar(arr, x0, x1, y, thick, rgb, alpha) -> None:
    if alpha <= 0.01:
        return
    y = int(y)
    xa, xb = int(min(x0, x1)), int(max(x0, x1))
    for dy in range(thick):
        disc_y = y + dy
        # A 1px bar via a thin mask is cheaper than discs.
        h, w = arr.shape[:2]
        yy = disc_y
        if yy < 0 or yy >= h:
            continue
        xa2, xb2 = max(0, xa), min(w, xb)
        if xa2 >= xb2:
            continue
        mask = np.ones((1, xb2 - xa2), dtype=bool)
        _paint_mask(arr, xa2, yy, xb2, yy + 1, mask, rgb, alpha)


def _quad(p0, p1, p2, t: float):
    u = 1.0 - t
    x = u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0]
    y = u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1]
    return x, y


def arc(arr, p0, p1, p2, sweep: float, radius: int, rgb, alpha) -> None:
    if sweep <= 0.02 or alpha <= 0.01:
        return
    steps = max(8, int(28 * sweep))
    for s in range(steps + 1):
        x, y = _quad(p0, p1, p2, sweep * s / steps)
        disc(arr, x, y, radius, rgb, alpha)


def _pts(box):
    left, top, right, bot = box
    w = right - left
    h = bot - top
    return {
        "l": left,
        "t": top,
        "r": right,
        "b": bot,
        "w": w,
        "h": h,
        "cx": (left + right) * 0.5,
        "cy": (top + bot) * 0.5,
        "shield": (right + 6, top + h * 0.40),
        "staff": (right + 16, top + h * 0.10),
        "chest": ((left + right) * 0.5 + w * 0.04, (top + bot) * 0.5),
    }


def fx_guard(arr, i, box) -> None:
    t = _env(i)
    if t <= 0.01:
        return
    sx, sy = _pts(box)["shield"]
    disc(arr, sx, sy, 16 + 86 * t, GOLD, 0.28 * t)
    disc(arr, sx, sy, 6 + 34 * t, GOLD_HOT, 0.95 * t)
    for k in range(8):
        ang = (k / 8.0) * np.pi * 2 + 0.4
        dist = 18 + 108 * t
        disc(arr, sx + np.cos(ang) * dist, sy + np.sin(ang) * dist * 0.72, 5 + 3 * t, GOLD, 0.85 * t)


def fx_taunt(arr, i, box) -> None:
    cx, cy = _pts(box)["chest"]
    for phase in (0, 3, 6):
        age = i - phase
        if age < 0 or age > 7:
            continue
        u = age / 7.0
        ring(arr, cx, cy, 18 + 150 * u, 8, RED, (1.0 - u) * 0.92)
        disc(arr, cx, cy, 10 + 8 * (1.0 - u), (255, 180, 160), 0.35 * (1.0 - u))


def fx_fort(arr, i, box) -> None:
    t = _env(i)
    if t <= 0.01:
        return
    p = _pts(box)
    ellipse_ring(
        arr, p["cx"], p["cy"] - p["h"] * 0.04,
        p["w"] * (0.28 + 0.55 * t), p["h"] * (0.22 + 0.48 * t),
        8, GOLD, 0.9 * t,
    )
    ellipse_ring(
        arr, p["cx"], p["cy"] - p["h"] * 0.04,
        p["w"] * (0.16 + 0.30 * t), p["h"] * (0.12 + 0.26 * t),
        4, GOLD_HOT, 0.45 * t,
    )


def fx_combo(arr, i, box) -> None:
    step = i // 4
    local = i % 4
    alpha = [0.25, 1.0, 1.0, 0.0][local]
    if alpha <= 0.0:
        return
    p = _pts(box)
    yoff = [-p["h"] * 0.22, 0.0, p["h"] * 0.22][step]
    sweep = [0.45, 1.0, 1.0, 1.0][local]
    p0 = (p["r"] - p["w"] * 0.05, p["cy"] + yoff - p["h"] * 0.28)
    p1 = (p["r"] + 96, p["cy"] + yoff - 10)
    p2 = (p["r"] + 10, p["cy"] + yoff + p["h"] * 0.30)
    arc(arr, p0, p1, p2, sweep, 8, GOLD, alpha)
    arc(arr, p0, p1, p2, sweep, 3, WHITE, alpha)


def fx_dash(arr, i, box, stop_x: float | None = None) -> None:
    t = [0.0, 0.25, 0.5, 0.8, 1.0, 1.0, 0.85, 0.45, 0.18, 0.0, 0.0, 0.0][i]
    if t <= 0.01:
        return
    p = _pts(box)
    end = p["l"] - 8
    if stop_x is not None:
        end = min(end, stop_x - 6)
    for k in range(7):
        y = p["t"] + 16 + k * (p["h"] / 7.0)
        length = 24 + 170 * t
        hbar(arr, end - length, end, y, 3, (255, 236, 200), 0.75 * t)


def _column(arr, x: float, y0: float, y1: float, width: int, rgb, alpha: float) -> None:
    if alpha <= 0.01 or width < 1:
        return
    h, w = arr.shape[:2]
    xa = int(x - width / 2)
    xb = xa + int(width)
    ya, yb = int(y0), int(y1)
    xa2, xb2 = max(0, xa), min(w, xb)
    ya2, yb2 = max(0, ya), min(h, yb)
    if xa2 >= xb2 or ya2 >= yb2:
        return
    mask = np.ones((yb2 - ya2, xb2 - xa2), dtype=bool)
    _paint_mask(arr, xa2, ya2, xb2, yb2, mask, rgb, alpha)


def fx_flash(arr, i, box) -> None:
    t = _env(i)
    if t <= 0.01:
        return
    p = _pts(box)
    x = p["r"] + 14
    reach = (p["h"] + 40) * t
    top = p["b"] - reach
    _column(arr, x, top, p["b"], 20, GOLD, 0.82 * t)
    _column(arr, x, top, p["b"], 6, WHITE, 0.95 * t)
    disc(arr, x, top, 18 + 12 * t, GOLD_HOT, 0.95 * t)


def fx_heal(arr, i, box) -> None:
    t = _env(i)
    if t <= 0.01:
        return
    x, y = _pts(box)["staff"]
    disc(arr, x, y, 18 + 78 * t, GREEN, 0.30 * t)
    disc(arr, x, y, 6 + 36 * t, GREEN_HOT, 0.92 * t)
    for k in range(4):
        ang = k * (np.pi / 2) + i * 0.3
        dist = 14 + 52 * t
        disc(arr, x + np.cos(ang) * dist, y + np.sin(ang) * dist, 4, WHITE, 0.8 * t)


def fx_bless(arr, i, box) -> None:
    t = _env(i)
    if t <= 0.01:
        return
    p = _pts(box)
    ox, oy = p["staff"]
    length = 210 * t
    angles = [-100, -70, -45, -20, 8, 36, 64]
    for ang_deg in angles:
        ang = np.deg2rad(ang_deg)
        # Fan up and forward. Screen Y grows downward, so negative sin travels up.
        ex = ox + np.cos(ang) * length
        ey = oy + np.sin(ang) * length
        steps = max(8, int(length / 3))
        for s in range(1, steps + 1):
            u = s / steps
            disc(arr, ox + (ex - ox) * u, oy + (ey - oy) * u, 7 if s == steps else 5, GOLD, 0.92 * t)
    disc(arr, ox, oy, 10 + 22 * t, GOLD_HOT, 0.95 * t)


def fx_barrier(arr, i, box) -> None:
    t = _env(i)
    if t <= 0.01:
        return
    p = _pts(box)
    cx = p["r"] + 40
    cy = p["cy"]
    ellipse_ring(arr, cx, cy, 16 + 22 * t, p["h"] * (0.18 + 0.55 * t), 7, CYAN, 0.92 * t)
    ellipse_ring(arr, cx, cy, 8 + 10 * t, p["h"] * (0.08 + 0.28 * t), 3, CYAN_HOT, 0.55 * t)


def _bolt(arr, i, box, core, hot, shape: str) -> None:
    p = _pts(box)
    origin = (p["r"] - p["w"] * 0.02, p["t"] + p["h"] * 0.20)
    travel = [0.0, 0.05, 0.12, 0.24, 0.40, 0.58, 0.76, 0.9, 1.0, 1.0, 1.0, 1.0][i]
    alpha = [0.35, 0.7, 1.0, 1.0, 1.0, 1.0, 1.0, 0.85, 0.45, 0.16, 0.0, 0.0][i]
    radius = [10, 16, 24, 32, 40, 46, 46, 36, 22, 12, 0, 0][i]
    if alpha <= 0.01 or radius <= 0:
        return
    x = origin[0] + 280 * travel
    y = origin[1] + 8 * travel
    painter = diamond if shape == "diamond" else disc
    for k, trail in enumerate((0.22, 0.14, 0.07)):
        painter(arr, x - 28 * (k + 1), y, radius * (0.7 - 0.15 * k), core, alpha * 0.55)
    painter(arr, x, y, radius + 18, core, alpha * 0.28)
    painter(arr, x, y, radius, hot, alpha)


def fx_bolt(arr, i, box) -> None:
    _bolt(arr, i, box, PURPLE, PURPLE_HOT, "disc")


def fx_fire(arr, i, box) -> None:
    _bolt(arr, i, box, ORANGE, ORANGE_HOT, "disc")


def fx_ice(arr, i, box) -> None:
    _bolt(arr, i, box, CYAN, CYAN_HOT, "diamond")


FX = {
    "SK_TNK_001": fx_guard,
    "SK_TNK_002": fx_taunt,
    "SK_TNK_003": fx_fort,
    "SK_DPS_001": fx_combo,
    "SK_DPS_002": fx_dash,
    "SK_DPS_003": fx_flash,
    "SK_HLR_001": fx_heal,
    "SK_HLR_002": fx_bless,
    "SK_HLR_003": fx_barrier,
    "SK_MAG_001": fx_bolt,
    "SK_MAG_002": fx_fire,
    "SK_MAG_003": fx_ice,
}

# Fixed stage so travel stays inside the frame instead of being cropped away.
STAGE = {
    "SK_DPS_002": (780, 520, 170),
    "SK_HLR_002": (620, 640, 250),
    "SK_MAG_001": (760, 520, 190),
    "SK_MAG_002": (760, 520, 190),
    "SK_MAG_003": (760, 520, 190),
    "SK_HLR_003": (640, 520, 200),
    "SK_DPS_003": (620, 540, 230),
}


def _stage(skill_id: str) -> tuple[int, int, int]:
    return STAGE.get(skill_id, (580, 520, 270))


def _shift(skill_id: str, i: int) -> tuple[int, int]:
    if skill_id == "SK_DPS_002":
        dx = [-10, 20, 70, 130, 200, 270, 250, 180, 120, 80, 50, 30][i]
        dy = [0, -8, -18, -10, 0, 6, 0, 4, 0, 0, 0, 0][i]
        return dx, dy
    if skill_id == "SK_TNK_002":
        return [0, 4, 10, 18, 26, 18, 8, 0, 0, 0, 0, 0][i], [0, -2, -6, -2, 0, 2, 0, 0, 0, 0, 0, 0][i]
    if skill_id == "SK_TNK_001":
        return [0, 2, 6, 10, 8, 2, 0, -2, 0, 0, 0, 0][i], 0
    if skill_id == "SK_DPS_001":
        return [0, 8, 16, 6, 0, 10, 18, 6, 0, 8, 14, 0][i], [0, -4, 2, 6, 0, -4, 2, 6, 0, -2, 2, 0][i]
    return 0, [0, -2, 0, 2, 0, -2, 0, 2, 0, -1, 0, 0][i]


def render_skill(sprites: dict[int, np.ndarray], clean: list[int], skill_id: str) -> list[np.ndarray]:
    width, height, feet_x = _stage(skill_id)
    feet_y = height - 22
    fx = FX[skill_id]
    frames: list[np.ndarray] = []
    placed: list[tuple[int, int, int]] = []
    for i in range(FRAME_COUNT):
        arr = np.zeros((height, width, 4), dtype=np.uint8)
        pose = _pick(clean, POSES[skill_id][i])
        sprite = sprites[pose]
        dx, dy = _shift(skill_id, i)
        sh, sw = sprite.shape[:2]
        left = int(feet_x + dx - sw / 2)
        top = int(feet_y + dy - sh)
        box = (left, top, left + sw, top + sh)
        if skill_id == "SK_DPS_002":
            # Dash trail is FX-only — never paste a translucent body afterimage.
            stop = placed[i - 2][0] if i >= 2 else None
            fx_dash(arr, i, box, stop)
        _blit(arr, sprite, left, top)
        placed.append((left, top, pose))
        if skill_id != "SK_DPS_002":
            fx(arr, i, box)
        frames.append(arr)
    return frames


def _save(frames: list[np.ndarray], folder: Path) -> list[str]:
    folder.mkdir(parents=True, exist_ok=True)
    names = []
    for i, arr in enumerate(frames):
        name = f"frame_{i:02d}.png"
        Image.fromarray(arr, "RGBA").save(folder / name)
        names.append(name)
    return names


def _motion_score(frames: list[np.ndarray]) -> float:
    a = frames[0].astype(np.int16)
    b = frames[6].astype(np.int16)
    return float(np.mean(np.abs(a - b)))


def build(only: set[str] | None = None) -> None:
    doc = json.loads(MANIFEST.read_text())
    members = doc.get("members", {})
    for key, job, _name in MEMBERS:
        if only and key not in only:
            continue
        folder = DRAFTS / key
        clean = clean_indices(folder)
        sprites = {i: load_sprite(folder, i) for i in range(8)}
        block = {}
        for skill_id in JOB_SKILLS[job]:
            frames = render_skill(sprites, clean, skill_id)
            score = _motion_score(frames)
            dest = OUT / key / skill_id
            names = _save(frames, dest)
            rel = f"res://assets/sprites/skills/frames/members/{key}/{skill_id}"
            width, height, feet_x = _stage(skill_id)
            block[skill_id] = {
                "name": SKILL_NAMES[skill_id],
                "dir": rel,
                "frames": names,
                "impact_frame": IMPACT,
                **({"hit_frames": HIT_FRAMES[skill_id]} if skill_id in HIT_FRAMES else {}),
                "anchor": [round(feet_x / width, 4), round((height - 22) / height, 4)],
                "scale": round(1.0 / SCALE, 4),
            }
            print(f"{key} {skill_id} motion {score:.1f} clean {clean}")
            if score < 4.0:
                print(f"  WARN low motion {key} {skill_id}")
        members[key] = block
    doc["members"] = members
    MANIFEST.write_text(json.dumps(doc, indent=2, ensure_ascii=False) + "\n")
    print(f"wrote {MANIFEST}")


def contact_sheets(only: set[str] | None = None) -> None:
    dest = Path("/tmp/skill_casts/bench")
    dest.mkdir(parents=True, exist_ok=True)
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/wqy/wqy-microhei.ttc", 22)
        small = ImageFont.truetype("/usr/share/fonts/truetype/wqy/wqy-microhei.ttc", 16)
    except OSError:
        font = ImageFont.load_default()
        small = font
    for key, job, name in MEMBERS:
        if only and key not in only:
            continue
        skills = JOB_SKILLS[job]
        cell_w, cell_h = 150, 130
        label_h = 28
        sheet = Image.new("RGBA", (cell_w * 12, (cell_h + label_h) * 3), (18, 16, 22, 255))
        draw = ImageDraw.Draw(sheet)
        for row, skill_id in enumerate(skills):
            folder = OUT / key / skill_id
            draw.text((8, row * (cell_h + label_h) + 4), f"{name}  {SKILL_NAMES[skill_id]}", fill=(255, 214, 120, 255), font=font)
            for col in range(12):
                im = Image.open(folder / f"frame_{col:02d}.png").convert("RGBA")
                im.thumbnail((cell_w - 8, cell_h - 8), Image.Resampling.NEAREST)
                x = col * cell_w + (cell_w - im.width) // 2
                y = row * (cell_h + label_h) + label_h + (cell_h - label_h - im.height) // 2
                sheet.alpha_composite(im, (x, y))
                draw.text((col * cell_w + 6, row * (cell_h + label_h) + label_h - 2), f"{col:02d}", fill=(180, 180, 180, 255), font=small)
        out = dest / f"{key}.png"
        sheet.convert("RGB").save(out)
        print(out, sheet.size)


def main() -> None:
    sheets = "--sheets" in sys.argv
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    only = set(args) if args else None
    if "--sheets-only" not in sys.argv:
        build(only)
    if sheets:
        contact_sheets(only)


if __name__ == "__main__":
    main()
