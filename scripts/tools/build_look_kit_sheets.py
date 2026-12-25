#!/usr/bin/env python3
"""Build the 18 active elf/orc look-kit combat sheets.

Each kit reuses one human motion source. Skin is recolored from a face flood
fill so pale cheeks change and goggles, beards, gold trim, and hair do not.
Elf ears, orc ears, and tusks attach to the tracked head on every frame.
Bow kits stay reserved.

    python3 scripts/tools/build_look_kit_sheets.py
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CHAR = ROOT / "assets/sprites/characters"
OUT = CHAR / "look_kits"

# Face seeds sit on the cheek of combat_00. Regions bound the flood so it
# cannot walk into hair, beard, or armor. Hands are collected separately,
# because attack poses move them off the idle boxes.
SOURCES = {
    "tank": {
        "dir": CHAR / "tank",
        "box": (74, 40, 110, 64),
        "face": (76, 36, 108, 62),
        "seeds": [(94, 48), (92, 50), (90, 48), (86, 50), (90, 46), (84, 52), (92, 44)],
        "region": (68, 28, 110, 58),
        "ear_y": 48,
        "hands": [
            {"seed": (38, 74), "box": (28, 66, 52, 90)},
            {"seed": (128, 78), "box": (118, 72, 140, 90)},
        ],
        "hair": None,
        "protect": "beard",
    },
    "hilda": {
        "dir": CHAR / "motion_drafts/tank_hilda",
        "box": (86, 26, 118, 48),
        "face": (90, 22, 116, 50),
        "seeds": [(102, 38), (100, 40), (98, 42), (102, 28), (100, 36)],
        "region": (82, 12, 120, 56),
        "ear_y": 36,
        "hands": [],
        "hair": "copper",
    },
    "nera": {
        "dir": CHAR / "motion_drafts/dps_nera",
        "box": (74, 26, 114, 50),
        "face": (82, 26, 112, 52),
        "seeds": [(96, 40), (98, 38), (94, 42), (92, 36)],
        "region": (74, 18, 116, 56),
        "ear_y": 38,
        "hands": [
            {"seed": (76, 56), "box": (68, 50, 86, 66)},
            {"seed": (92, 84), "box": (82, 76, 102, 92)},
        ],
        "hair": None,
    },
    "voss": {
        "dir": CHAR / "motion_drafts/dps_voss",
        "box": (86, 28, 120, 50),
        "face": (88, 26, 118, 52),
        "seeds": [(104, 40), (102, 38), (100, 36), (98, 42)],
        "region": (78, 16, 122, 56),
        "ear_y": 37,
        "hands": [],
        "hair": None,
        "protect": "gray",
    },
    "lune": {
        "dir": CHAR / "motion_drafts/healer_lune",
        "box": (82, 36, 120, 58),
        "face": (86, 36, 120, 60),
        "seeds": [(100, 48), (98, 46), (96, 50), (102, 48)],
        "region": (78, 30, 124, 64),
        "ear_y": 46,
        "hands": [
            {"seed": (110, 72), "box": (102, 62, 118, 84)},
            {"seed": (84, 84), "box": (78, 78, 92, 92)},
        ],
        "hair": None,
        "protect": "silver",
    },
    "theo": {
        "dir": CHAR / "motion_drafts/healer_theo",
        "box": (86, 30, 120, 56),
        "face": (88, 32, 120, 58),
        "seeds": [(106, 46), (104, 48), (110, 42), (100, 46)],
        "region": (80, 18, 124, 62),
        "ear_y": 44,
        "hands": [
            {"seed": (88, 86), "box": (80, 78, 98, 96)},
            {"seed": (112, 80), "box": (104, 72, 122, 90)},
        ],
        "hair": None,
        "protect": "brown",
    },
    "ysolde": {
        "dir": CHAR / "motion_drafts/mage_ysolde",
        "box": (104, 22, 140, 48),
        "face": (112, 22, 140, 48),
        "seeds": [(124, 34), (126, 36), (122, 36), (120, 34)],
        "region": (104, 14, 144, 52),
        "ear_y": 34,
        "hands": [
            {"seed": (106, 75), "box": (98, 68, 116, 84)},
            {"seed": (136, 74), "box": (126, 66, 146, 86)},
        ],
        "hair": "red",
    },
    "quill": {
        "dir": CHAR / "motion_drafts/mage_quill",
        "box": (96, 14, 136, 46),
        "face": (104, 16, 136, 46),
        "seeds": [(116, 34), (118, 32), (114, 36), (112, 30), (120, 38), (120, 22)],
        "region": (96, 10, 142, 50),
        "ear_y": 30,
        "hands": [
            {"seed": (105, 82), "box": (96, 74, 116, 92)},
            {"seed": (130, 71), "box": (122, 64, 138, 78)},
        ],
        "hair": None,
    },
    "lord": {
        "dir": CHAR / "lord",
        "box": (72, 36, 110, 64),
        "face": (74, 40, 108, 68),
        "seeds": [(90, 52), (88, 54), (86, 56), (91, 50), (90, 48), (92, 54)],
        "region": (68, 36, 112, 72),
        "ear_y": 52,
        "hands": [],
        "hair": "blonde",
    },
}

# Attack poses whose head template no longer matches frame 0.
OFFSET_OVERRIDE = {
    # Frame 5 raises the hammer. (-16, 8) keeps the cheek flood on the face;
    # (-18, 1) landed on the goggles and left the jaw peach.
    "tank": {5: (-16, 8)},
    "lord": {5: (-10, 2), 6: (-14, 2)},
}

KITS = {
    "elf_tank_heavy": ("tank", "elf", (168, 112, 74), None),
    "elf_tank_guard": ("hilda", "elf", (176, 118, 78), "dark"),
    "elf_dps_blade": ("nera", "elf", (186, 128, 86), None),
    "elf_healer_light": ("lune", "elf", (198, 176, 196), None),
    "elf_healer_elder": ("theo", "elf", (198, 168, 156), None),
    "elf_mage_adept": ("ysolde", "elf", (232, 198, 176), "silver"),
    "elf_mage_elder": ("quill", "elf", (214, 176, 146), None),
    "elf_lord_crown": ("lord", "elf", (176, 124, 86), "dark"),
    "elf_lord_fur": ("lord", "elf", (236, 210, 196), "silver_fur"),
    "orc_tank_heavy": ("tank", "orc", (112, 142, 78), None),
    "orc_tank_guard": ("hilda", "orc", (118, 148, 82), "black"),
    "orc_dps_blade": ("voss", "orc", (108, 138, 74), None),
    "orc_healer_light": ("lune", "orc", (132, 164, 96), None),
    "orc_healer_elder": ("theo", "orc", (104, 132, 70), None),
    "orc_mage_adept": ("ysolde", "orc", (120, 150, 84), "black"),
    "orc_mage_elder": ("quill", "orc", (96, 124, 68), None),
    "orc_lord_crown": ("lord", "orc", (108, 136, 74), "dark"),
    "orc_lord_fur": ("lord", "orc", (126, 154, 90), "silver_fur"),
}

# Right edge attaches to the cheek. Tip runs back and slightly up.
ELF_EAR = [
    "..............oo",
    "............ooho",
    "..........ooiiio",
    "........ooiiiiio",
    "......ooiiiiiio.",
    "....ooiiiiiiio..",
    "..ooiiiiiiiio...",
    "ooiiiiiiiio.....",
    ".ooiiiiiio......",
    "..ooooooo.......",
]
ORC_EAR = [
    "........oo",
    "......ooho",
    "....ooiiio",
    "..ooiiiiio",
    "ooiiiiiio.",
    ".ooiiiio..",
    "..ooooo...",
]
TUSK = [
    ".oo",
    "owi",
    "owi",
    "owi",
    ".oo",
]


def load(path: Path) -> np.ndarray:
    return np.array(Image.open(path).convert("RGBA"))


def track(frames: list[np.ndarray], box: tuple[int, int, int, int], radius: int = 18) -> list[tuple[int, int]]:
    x0, y0, x1, y1 = box
    tmpl = frames[0][y0:y1, x0:x1].astype(np.int16)
    mask = tmpl[:, :, 3] > 40
    th, tw = tmpl.shape[:2]
    offsets = [(0, 0)]
    prev = (0, 0)
    for fi in range(1, len(frames)):
        img = frames[fi].astype(np.int16)
        best = None
        best_score = 1e18
        for dy in range(prev[1] - radius, prev[1] + radius + 1):
            for dx in range(prev[0] - radius, prev[0] + radius + 1):
                yy, xx = y0 + dy, x0 + dx
                if yy < 0 or xx < 0 or yy + th > img.shape[0] or xx + tw > img.shape[1]:
                    continue
                patch = img[yy : yy + th, xx : xx + tw]
                both = mask & (patch[:, :, 3] > 40)
                if both.sum() < mask.sum() * 0.42:
                    continue
                diff = np.abs(patch[:, :, :3] - tmpl[:, :, :3]).sum(axis=2)
                score = float(diff[both].mean()) + (1.0 - both.sum() / max(1, int(mask.sum()))) * 90.0
                score += 0.35 * (abs(dx - prev[0]) + abs(dy - prev[1]))
                if score < best_score:
                    best_score = score
                    best = (dx, dy)
        if best is None or best_score > 150:
            best = _search_from_origin(img, tmpl, mask, (x0, y0), prev)
        prev = best
        offsets.append(prev)
    return offsets


def _search_from_origin(img, tmpl, mask, origin, prev) -> tuple[int, int]:
    x0, y0 = origin
    th, tw = tmpl.shape[:2]
    best = prev
    best_score = 1e18
    for dy in range(-32, 33):
        for dx in range(-36, 37):
            yy, xx = y0 + dy, x0 + dx
            if yy < 0 or xx < 0 or yy + th > img.shape[0] or xx + tw > img.shape[1]:
                continue
            patch = img[yy : yy + th, xx : xx + tw]
            both = mask & (patch[:, :, 3] > 40)
            if both.sum() < mask.sum() * 0.35:
                continue
            diff = np.abs(patch[:, :, :3] - tmpl[:, :, :3]).sum(axis=2)
            score = float(diff[both].mean())
            if score < best_score:
                best_score = score
                best = (dx, dy)
    return best


def lum(px: np.ndarray) -> float:
    return float(0.30 * px[0] + 0.59 * px[1] + 0.11 * px[2])


def chroma(px: np.ndarray) -> int:
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    return max(r, g, b) - min(r, g, b)


def dist(a, b) -> int:
    return abs(int(a[0]) - int(b[0])) + abs(int(a[1]) - int(b[1])) + abs(int(a[2]) - int(b[2]))


def blocked_skin(px: np.ndarray) -> bool:
    """Reject cloth, outline, beard, eye white, and yellow metal. Pale warm cheeks stay in."""
    r, g, b, a = (int(v) for v in px)
    if a < 250:
        return True
    light = lum(px)
    if light < 62:
        return True
    if b > r + 4:
        return True
    # White beard, coat, silver hair, and eye whites. Cheeks keep more chroma.
    if min(r, g, b) >= 188 and chroma(px) <= 42:
        return True
    if light >= 198 and chroma(px) < 28 and b >= r - 12:
        return True
    # Saturated red cloth and scarves. Shaded cheeks keep more green and blue.
    if r >= 90 and r >= g + 40 and r >= b + 40 and g <= 100:
        shaded_cheek = b >= 50 and g >= 78 and chroma(px) < 120
        if not shaded_cheek:
            return True
    return False


def is_eye_white(px: np.ndarray) -> bool:
    """Near-gray eye whites. Pale cheeks keep a warmer red lead."""
    r, g, b, a = (int(v) for v in px)
    if a < 250:
        return False
    return min(r, g, b) >= 200 and chroma(px) <= 36 and (r - b) <= 28


def is_metal(px: np.ndarray) -> bool:
    """Yellow brass and bronze. Tan cheeks stay warmer, with red well above green."""
    r, g, b, a = (int(v) for v in px)
    if a < 250:
        return False
    if g >= r - 28 and g >= b + 28 and b <= 150 and r >= 120 and lum(px) >= 70:
        return True
    if chroma(px) < 22 and 70 < lum(px) < 210:
        return True
    return False


def is_skin(px: np.ndarray, hair: str | None = None, protect: str | None = None) -> bool:
    """Exposed peach or pale cheek. Hair, leather-dark brown, and metal stay out."""
    if blocked_skin(px) or _hair_pixel(px, hair) or is_metal(px) or _protected(px, protect):
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    light = lum(px)
    if light < 88 or b < 52:
        return False
    # Yellow bronze, brass, and gold trim. Peach keeps red well above green.
    if b <= 100 and (g - b) >= 48 and (r - g) < 48:
        return False
    if g >= r - 18 and (g - b) >= 28 and b <= 170:
        return False
    # Peach and tan. Coats sit closer to gray.
    if r >= 140 and r >= g + 16 and r >= b + 24:
        return True
    # Pale lord cheeks, still warmer than silver hair.
    if light >= 160 and r >= g + 8 and r >= b + 28 and b >= 150 and chroma(px) >= 28:
        return True
    return False


def skin_refs(
    frame: np.ndarray,
    seeds: list[tuple[int, int]],
    dx: int,
    dy: int,
    hair: str | None,
    protect: str | None = None,
) -> list[np.ndarray]:
    refs: list[np.ndarray] = []
    for sx, sy in seeds:
        placed = _seed_on_frame(frame, sx + dx, sy + dy, hair, protect)
        if placed is None:
            continue
        refs.append(frame[placed[1], placed[0], :3].copy())
    return refs


def near_skin(px: np.ndarray, refs: list[np.ndarray], limit: int) -> bool:
    if not refs:
        return False
    return min(dist(px, ref) for ref in refs) <= limit


def _seed_on_frame(
    frame: np.ndarray,
    sx: int,
    sy: int,
    hair: str | None = None,
    protect: str | None = None,
) -> tuple[int, int] | None:
    h, w = frame.shape[:2]
    if 0 <= sx < w and 0 <= sy < h and is_skin(frame[sy, sx], hair, protect):
        return sx, sy
    for rad in range(1, 6):
        for dy in range(-rad, rad + 1):
            for dx in range(-rad, rad + 1):
                x, y = sx + dx, sy + dy
                if 0 <= x < w and 0 <= y < h and is_skin(frame[y, x], hair, protect):
                    return x, y
    return None


def is_blonde_hair(px: np.ndarray) -> bool:
    """Gold hair, not pale cheek. Cheeks keep more blue than the hairline."""
    if not is_gold_hair(px):
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    return b <= 190 and (g - b) >= 40 and r >= 170


def flood_skin(
    frame: np.ndarray,
    seeds: list[tuple[int, int]],
    region: tuple[int, int, int, int],
    dx: int,
    dy: int,
    hair: str | None = None,
    protect: str | None = None,
    face: tuple[int, int, int, int] | None = None,
) -> np.ndarray:
    h, w = frame.shape[:2]
    x0, y0, x1, y1 = region[0] + dx, region[1] + dy, region[2] + dx, region[3] + dy
    mask = np.zeros((h, w), dtype=bool)
    stack: list[tuple[int, int]] = []
    refs = skin_refs(frame, seeds, dx, dy, hair, protect)
    for sx, sy in seeds:
        placed = _seed_on_frame(frame, sx + dx, sy + dy, hair, protect)
        if placed is None:
            continue
        px, py = placed
        if not (x0 <= px < x1 and y0 <= py < y1):
            continue
        if mask[py, px]:
            continue
        mask[py, px] = True
        stack.append((py, px))
    if refs:
        median = tuple(int(np.median([int(r[i]) for r in refs])) for i in range(3))
        while stack:
            y, x = stack.pop()
            for ny in (y - 1, y, y + 1):
                for nx in (x - 1, x, x + 1):
                    if ny == y and nx == x:
                        continue
                    if not (x0 <= nx < x1 and y0 <= ny < y1 and 0 <= nx < w and 0 <= ny < h):
                        continue
                    if mask[ny, nx]:
                        continue
                    px = frame[ny, nx]
                    if not is_skin(px, hair, protect):
                        continue
                    if not near_skin(px, refs, 120) and dist(px, frame[y, x]) > 64:
                        continue
                    if dist(px, median) > 170 and dist(px, frame[y, x]) > 70:
                        continue
                    mask[ny, nx] = True
                    stack.append((ny, nx))
        # Shaded forehead is farther from the bright cheek seeds than the first
        # flood allows. Match against the skin already found, not only the seeds.
        grown = [frame[y, x, :3] for y, x in zip(*np.nonzero(mask))]
        if grown:
            step = max(1, len(grown) // 32)
            refs = grown[::step]
        # Brows, goggles, glasses, and bangs split the face. Take matching skin
        # only inside the tracked face box, and only beside skin already found.
        # The wider region also covers hair, so a region-wide fill paints locks.
        box = face if face is not None else region
        fx0, fy0 = box[0] + dx - 2, box[1] + dy - 2
        fx1, fy1 = box[2] + dx + 2, box[3] + dy + 2
        for y in range(max(0, fy0), min(h, fy1)):
            for x in range(max(0, fx0), min(w, fx1)):
                if mask[y, x]:
                    continue
                px = frame[y, x]
                if not (is_skin(px, hair, protect) or _pale_cheek(px, hair)):
                    continue
                if not near_skin(px, refs, 120):
                    continue
                if not _near_mask(mask, x, y, 3):
                    continue
                mask[y, x] = True
        # Forehead and jaw edges sit just outside the seed box. Grow only onto
        # skin that still matches the cheek, so hair and brass stay out.
        pad = 6
        gx0, gy0 = max(0, x0 - pad), max(0, y0 - pad)
        gx1, gy1 = min(w, x1 + pad), min(h, y1 + pad)
        for _ in range(pad):
            added = False
            pending: list[tuple[int, int]] = []
            for y in range(gy0, gy1):
                for x in range(gx0, gx1):
                    if mask[y, x]:
                        continue
                    px = frame[y, x]
                    if not (is_skin(px, hair, protect) or _edge_skin(px, hair, protect) or _pale_cheek(px, hair)):
                        continue
                    if refs and not near_skin(px, refs, 110):
                        continue
                    if not _touches(mask, x, y):
                        continue
                    pending.append((y, x))
            for y, x in pending:
                mask[y, x] = True
                added = True
            if not added:
                break
        if hair == "blonde":
            _grow_lord_cheek(frame, mask, (x0, y0, x1, y1))
            _reclaim_lord_pale(frame, mask, (x0, y0, x1, y1))
        _reclaim_pale_face(frame, mask, face if face is not None else region, dx, dy, hair, protect)
    return mask


def _pale_warm(px: np.ndarray) -> bool:
    """Pale cheek or ear highlight the white-skin guard skips. Hair stays cooler."""
    if int(px[3]) < 250 or is_eye_white(px) or is_metal(px):
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    if lum(px) < 168 or r < 188:
        return False
    if b > r - 10:
        return False
    return r >= g - 2 and (r - b) >= 16 and chroma(px) <= 78


def _reclaim_pale_face(
    frame: np.ndarray,
    mask: np.ndarray,
    face: tuple[int, int, int, int],
    dx: int,
    dy: int,
    hair: str | None,
    protect: str | None,
) -> None:
    """Pull pale cheek and ear pixels that sit just off the seed flood."""
    h, w = frame.shape[:2]
    x0 = max(0, face[0] + dx - 8)
    y0 = max(0, face[1] + dy - 4)
    x1 = min(w, face[2] + dx + 6)
    y1 = min(h, face[3] + dy + 4)
    for _ in range(5):
        pending: list[tuple[int, int]] = []
        for y in range(y0, y1):
            for x in range(x0, x1):
                if mask[y, x]:
                    continue
                px = frame[y, x]
                if _hair_pixel(px, hair) or _protected(px, protect) or is_eye_white(px):
                    continue
                if not (is_skin(px, hair, protect) or _pale_warm(px) or _edge_skin(px, hair, protect)):
                    continue
                if not _touches(mask, x, y):
                    continue
                pending.append((y, x))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True


def _pale_lord_skin(px: np.ndarray) -> bool:
    """Pale lord cheek that the blonde-hair test also matches.

    Hair stays yellower: less blue, or a wider green-blue gap. Eye whites
    stay closer to gray, so red does not lead blue by enough.
    """
    if int(px[3]) < 250:
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    if lum(px) < 168 or r < 188:
        return False
    if b < 156 or (g - b) > 46:
        return False
    if r < b + 18 or r < g + 2:
        return False
    if chroma(px) > 78:
        return False
    return True


def _forehead_lord_skin(px: np.ndarray) -> bool:
    """Forehead highlights are yellower than the cheek, but bluer than the bangs."""
    if int(px[3]) < 250 or is_metal(px):
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    if lum(px) < 175 or r < 188 or b < 148:
        return False
    if r < b + 16 or chroma(px) > 90:
        return False
    # Deep gold bangs keep less blue.
    if b <= 150 and (g - b) >= 58:
        return False
    return True


def _lord_warm_face(px: np.ndarray) -> bool:
    """Cheek and brow skin the blonde test still claims.

    Bangs stay gold: little blue, or a wide green-blue gap. Face highlights
    keep more blue even when they read as blonde to the hair mask.
    """
    if int(px[3]) < 250 or is_metal(px):
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    if lum(px) < 150 or r < 180:
        return False
    if b <= 120 or (g - b) >= 68:
        return False
    if r < g + 4 or r < b + 24:
        return False
    if chroma(px) > 96:
        return False
    return True


def _face_neighbors(mask: np.ndarray, x: int, y: int) -> int:
    h, w = mask.shape
    n = 0
    for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
        if 0 <= ny < h and 0 <= nx < w and mask[ny, nx]:
            n += 1
    return n


def _reclaim_lord_pale(
    frame: np.ndarray,
    mask: np.ndarray,
    region: tuple[int, int, int, int],
) -> None:
    """Take pale cheek pixels the hair test stole, only where they touch skin.

    The same pale gold sits in the hair mass. Those pixels do not touch the
    face, so the hair recolor still owns them. Forehead highlights are yellower
    than the cheek test, so a second pass takes only pixels already boxed in
    by skin.
    """
    h, w = frame.shape[:2]
    x0, y0, x1, y1 = region
    for _ in range(8):
        pending: list[tuple[int, int]] = []
        for y in range(max(0, y0), min(h, y1)):
            for x in range(max(0, x0), min(w, x1)):
                if mask[y, x]:
                    continue
                px = frame[y, x]
                if not _pale_lord_skin(px) or _eye_white(frame, x, y):
                    continue
                if lum(px) >= 188 and chroma(px) <= 36 and _beside_pupil(frame, x, y):
                    continue
                if not _touches(mask, x, y):
                    continue
                pending.append((y, x))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True
    # Upper face only. Lower gold trim can share this highlight color.
    forehead_bottom = min(h, y0 + 12)
    for _ in range(6):
        pending = []
        for y in range(max(0, y0), forehead_bottom):
            for x in range(max(0, x0), min(w, x1)):
                if mask[y, x]:
                    continue
                px = frame[y, x]
                if not _forehead_lord_skin(px) or _eye_white(frame, x, y):
                    continue
                if _face_neighbors(mask, x, y) < 2:
                    continue
                pending.append((y, x))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True
    # Brow and cheek rim stay yellower than the pale-cheek test, and the bangs
    # split them from the flooded face. Grow only onto pixels that still touch
    # skin and are bluer than the gold hair.
    for _ in range(10):
        pending = []
        for y in range(max(0, y0), min(h, y1)):
            for x in range(max(0, x0), min(w, x1)):
                if mask[y, x]:
                    continue
                px = frame[y, x]
                if not _lord_warm_face(px) or _eye_white(frame, x, y):
                    continue
                if lum(px) >= 188 and chroma(px) <= 36 and _beside_pupil(frame, x, y):
                    continue
                if not _touches(mask, x, y):
                    continue
                pending.append((y, x))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True


def _eye_white(frame: np.ndarray, x: int, y: int) -> bool:
    """Eye whites are pale and sit next to the dark pupil. Cheeks do not."""
    px = frame[y, x]
    if chroma(px) > 22 or lum(px) < 190:
        return False
    h, w = frame.shape[:2]
    dark = 0
    for ny in range(max(0, y - 2), min(h, y + 3)):
        for nx in range(max(0, x - 2), min(w, x + 3)):
            if frame[ny, nx, 3] > 200 and lum(frame[ny, nx]) < 50:
                dark += 1
    return dark >= 2


def _beside_pupil(frame: np.ndarray, x: int, y: int) -> bool:
    """True when a pale pixel shares an edge with the dark pupil."""
    h, w = frame.shape[:2]
    for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
        if 0 <= ny < h and 0 <= nx < w and frame[ny, nx, 3] >= 250 and lum(frame[ny, nx]) < 42:
            return True
    return False


def _grow_lord_cheek(frame: np.ndarray, mask: np.ndarray, region: tuple[int, int, int, int]) -> None:
    """Lord highlights are nearly white, so the peach test leaves them behind.

    Grow only from skin already found, and stop at eye whites and yellow hair.
    The cheek rim beside the eye is cooler than the peach flood, so a second
    pass takes those pale pixels without painting the sclera or the collar.
    """
    h, w = frame.shape[:2]
    x0, y0, x1, y1 = region
    x0, y0 = max(0, x0 - 2), max(0, y0 - 2)
    x1, y1 = min(w, x1 + 2), min(h, y1 + 2)
    for _ in range(8):
        pending: list[tuple[int, int]] = []
        for y in range(y0, y1):
            for x in range(x0, x1):
                if mask[y, x]:
                    continue
                px = frame[y, x]
                if px[3] < 250 or lum(px) < 165:
                    continue
                r, g, b = int(px[0]), int(px[1]), int(px[2])
                if b > r + 2 or g > r + 6 or r < b + 6:
                    continue
                if chroma(px) > 58:
                    continue
                if (g - b) >= 42 and b <= 190:
                    continue
                if _eye_white(frame, x, y) or not _touches(mask, x, y):
                    continue
                pending.append((y, x))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True
    component = _largest_mask(mask)
    rows = [y for y in range(h) if int(component[y].sum()) >= 6]
    if not rows:
        return
    cheek_top, cheek_bot = min(rows), max(rows)
    for _ in range(6):
        pending = []
        for y in range(cheek_top, cheek_bot + 1):
            xs = np.where(component[y])[0]
            if len(xs) == 0:
                continue
            left, right = int(xs.min()), int(xs.max())
            for x in range(max(0, left - 1), min(w, right + 4)):
                if mask[y, x]:
                    continue
                px = frame[y, x]
                if px[3] < 250 or lum(px) < 175 or chroma(px) > 42:
                    continue
                if is_blonde_hair(px):
                    continue
                _r, g, b = int(px[0]), int(px[1]), int(px[2])
                if (g - b) >= 42 and b <= 190:
                    continue
                if lum(px) >= 188 and chroma(px) <= 36 and _beside_pupil(frame, x, y):
                    continue
                if not _touches(mask, x, y):
                    continue
                pending.append((y, x))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True


def _pale_cheek(px: np.ndarray, hair: str | None = None) -> bool:
    """Lord cheek highlights. Blonde hair stays yellower, with less blue."""
    if hair != "blonde":
        return False
    if blocked_skin(px) or is_blonde_hair(px) or is_metal(px) or is_eye_white(px):
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    if lum(px) < 170 or b < 168:
        return False
    return r >= g + 4 and r >= b + 24 and (g - b) < 42 and chroma(px) <= 64


def _edge_skin(px: np.ndarray, hair: str | None = None, protect: str | None = None) -> bool:
    """Shaded cheek rim the bright skin test skips. Hair and metal stay out."""
    if blocked_skin(px) or _hair_pixel(px, hair) or is_metal(px) or _protected(px, protect) or is_eye_white(px):
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    light = lum(px)
    if light < 72 or b < 40:
        return False
    if b <= 100 and (g - b) >= 48 and (r - g) < 48:
        return False
    if g >= r - 18 and (g - b) >= 28 and b <= 170:
        return False
    return r >= 120 and r >= g + 10 and r >= b + 16 and chroma(px) >= 28


def _near_mask(mask: np.ndarray, x: int, y: int, radius: int) -> bool:
    h, w = mask.shape
    y0, y1 = max(0, y - radius), min(h, y + radius + 1)
    x0, x1 = max(0, x - radius), min(w, x + radius + 1)
    return bool(mask[y0:y1, x0:x1].any())


def _touches(mask: np.ndarray, x: int, y: int) -> bool:
    h, w = mask.shape
    for ny in (y - 1, y, y + 1):
        for nx in (x - 1, x, x + 1):
            if ny == y and nx == x:
                continue
            if 0 <= ny < h and 0 <= nx < w and mask[ny, nx]:
                return True
    return False


def _hair_pixel(px: np.ndarray, hair: str | None) -> bool:
    if hair == "blonde":
        return is_blonde_hair(px)
    if hair == "red":
        return is_red_hair(px)
    if hair == "copper":
        return is_copper_hair(px)
    return False


def is_tank_beard(px: np.ndarray) -> bool:
    """Pale beard and mustache. Cheeks keep more chroma and a wider red-blue gap."""
    if int(px[3]) < 250 or lum(px) < 130:
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    return chroma(px) <= 64 and b >= 118 and (r - b) <= 62


def is_white_beard(px: np.ndarray) -> bool:
    """Cool white beard. Warm cheeks keep a wider red lead and more chroma."""
    if int(px[3]) < 250 or lum(px) < 130:
        return False
    r, _g, b = int(px[0]), int(px[1]), int(px[2])
    if chroma(px) <= 34 and b >= 140 and (r - b) <= 36:
        return True
    return (r - b) <= 28 and chroma(px) <= 40 and b >= 150 and lum(px) >= 160


def is_brown_hair(px: np.ndarray) -> bool:
    """Theo's brown locks, including warm highlights. Cheeks stay greener and bluer."""
    if int(px[3]) < 250:
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    light = lum(px)
    # Bright cheek highlights share the brown-hair hue. Hair stays less blue.
    if light >= 148 and g >= 142 and b >= 98:
        return False
    if light < 70 or light > 225:
        return False
    if b > 118 or g > 168:
        return False
    if g >= 120 and b >= 100 and (r - b) < 70:
        return False
    return r >= g + 18 and r >= b + 36


def is_silver_hair(px: np.ndarray) -> bool:
    """Lune's lavender-silver hair. Pale cheeks stay warmer, with red ahead of blue."""
    if int(px[3]) < 250:
        return False
    r, _g, b = int(px[0]), int(px[1]), int(px[2])
    if lum(px) < 140 or b < 150:
        return False
    return b >= r - 8 and chroma(px) <= 52


def is_gray_hair(px: np.ndarray) -> bool:
    """Voss's gray-pink hair. The cheek stays much redder than it is blue."""
    if int(px[3]) < 250 or lum(px) < 80:
        return False
    r, _g, b = int(px[0]), int(px[1]), int(px[2])
    return chroma(px) <= 58 and b >= 100 and (r - b) <= 58


def _protected(px: np.ndarray, protect: str | None) -> bool:
    if protect == "beard":
        return is_white_beard(px)
    if protect == "brown":
        return is_brown_hair(px)
    if protect == "gray":
        return is_gray_hair(px)
    if protect == "silver":
        return is_silver_hair(px)
    return False


def _warm_skin(px: np.ndarray) -> bool:
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    return r >= 140 and r >= g + 8 and r >= b + 16


def recolor_mask(frame: np.ndarray, mask: np.ndarray, target: tuple[int, int, int]) -> None:
    ys, xs = np.nonzero(mask)
    if len(ys) == 0:
        return
    lights = [lum(frame[y, x]) for y, x in zip(ys.tolist(), xs.tolist())]
    src_mid = float(np.median(lights))
    for y, x in zip(ys.tolist(), xs.tolist()):
        ratio = lum(frame[y, x]) / max(1.0, src_mid)
        ratio = min(1.28, max(0.46, ratio))
        frame[y, x, 0] = int(max(0, min(255, round(target[0] * ratio))))
        frame[y, x, 1] = int(max(0, min(255, round(target[1] * ratio))))
        frame[y, x, 2] = int(max(0, min(255, round(target[2] * ratio))))


def is_gold_hair(px: np.ndarray) -> bool:
    r, g, b, a = (int(v) for v in px)
    if a < 250:
        return False
    light = lum(px)
    if light < 96 or light > 248:
        return False
    if b > r + 6:
        return False
    if r < g - 8 or g < b - 6:
        return False
    return True


def is_red_hair(px: np.ndarray) -> bool:
    r, g, b, a = (int(v) for v in px)
    if a < 250:
        return False
    # Hair highlights stay low in blue. Cheeks and the staff hand keep more blue,
    # and the old cap classified that peach as hair.
    return r >= 80 and r >= g + 28 and r >= b + 28 and g <= 186 and b <= 108


def is_copper_hair(px: np.ndarray) -> bool:
    """Hilda bangs and ponytail. Peach cheeks and yellow shield gold stay out."""
    r, g, b, a = (int(v) for v in px)
    if a < 250:
        return False
    if b > 70 or g > 128 or r < 72:
        return False
    if r < g + 32 or r < b + 36:
        return False
    if g >= 95 and b >= 28 and g >= r - 70:
        return False
    return True


def is_copper_shade(px: np.ndarray) -> bool:
    """Dark ponytail shadow. Leather and gray armor keep more green or blue."""
    r, g, b, a = (int(v) for v in px)
    if a < 250:
        return False
    light = lum(px)
    if light < 8 or light > 78:
        return False
    if g > 46 or b > 42:
        return False
    if r < g + 6 or r < b + 4:
        return False
    return True


def hair_mask(
    frame: np.ndarray,
    kind: str | None,
    face: tuple[int, int, int, int],
    dx: int,
    dy: int,
    skin: np.ndarray,
) -> np.ndarray:
    mask = np.zeros(frame.shape[:2], dtype=bool)
    if not kind:
        return mask
    if kind == "copper":
        _mask_copper_hair(frame, mask, face, dx, dy, skin)
        return mask
    h, w = frame.shape[:2]
    face_top = face[1] + dy
    y1 = min(h, face[3] + dy + 8)
    for y in range(0, y1):
        for x in range(w):
            if skin[y, x]:
                continue
            px = frame[y, x]
            if kind == "blonde":
                in_face = face[0] + dx <= x < face[2] + dx and face[1] + dy <= y < face[3] + dy
                crown = y <= face_top + 1
                ponytail = x < face[0] + dx + 2 and y < face[3] + dy + 52
                if in_face and not is_blonde_hair(px):
                    continue
                if not in_face and not (crown or ponytail):
                    continue
                if is_blonde_hair(px) or (not in_face and is_gold_hair(px)):
                    mask[y, x] = True
            elif kind == "red" and is_red_hair(px):
                mask[y, x] = True
    if kind == "blonde":
        _grow_blonde_hair(frame, mask, face, dx, dy, skin)
    elif kind == "red":
        _extend_red_ponytail(frame, mask, face, dx, dy)
        _grow_red_shade(frame, mask, spec_collar(face, dy))
        _grow_red_highlight(frame, mask, face, dx, dy, skin)
    return mask


def _red_highlight(px: np.ndarray) -> bool:
    """Warm hair shine the red-hair test skips. Gold trim keeps more green and less blue gap."""
    r, g, b, a = (int(v) for v in px)
    if a < 250:
        return False
    if lum(px) < 150 or r < 180:
        return False
    if g > 214 or b > 176:
        return False
    if g >= r - 6:
        return False
    return r >= b + 28 and r >= g + 8


def _copper_zone(
    face: tuple[int, int, int, int],
    dx: int,
    dy: int,
    x: int,
    y: int,
) -> bool:
    """Bangs sit on the forehead. The ponytail hangs behind the shoulder.

    Shield gold, boot leather, and the helmet plume share copper hues, so the
    search stays inside these two tracked boxes.
    """
    # The back lock starts under the helmet rim, above the old ponytail box.
    bang = face[0] + dx - 22 <= x < face[2] + dx + 2 and face[1] + dy - 10 <= y < face[3] + dy + 2
    pony = face[0] + dx - 40 <= x < face[0] + dx + 10 and face[1] + dy - 2 <= y < face[3] + dy + 36
    return bang or pony


def _mask_copper_hair(
    frame: np.ndarray,
    mask: np.ndarray,
    face: tuple[int, int, int, int],
    dx: int,
    dy: int,
    skin: np.ndarray,
) -> None:
    h, w = frame.shape[:2]
    for y in range(h):
        for x in range(w):
            if skin[y, x] or not _copper_zone(face, dx, dy, x, y):
                continue
            if is_copper_hair(frame[y, x]):
                mask[y, x] = True
    for _ in range(6):
        pending: list[tuple[int, int]] = []
        ys, xs = np.nonzero(mask)
        for y, x in zip(ys.tolist(), xs.tolist()):
            for ny in (y - 1, y, y + 1):
                for nx in (x - 1, x, x + 1):
                    if not (0 <= ny < h and 0 <= nx < w) or mask[ny, nx] or skin[ny, nx]:
                        continue
                    if not _copper_zone(face, dx, dy, nx, ny):
                        continue
                    if is_copper_shade(frame[ny, nx]):
                        pending.append((ny, nx))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True


def spec_collar(face: tuple[int, int, int, int], dy: int) -> int:
    return face[3] + dy + 6


def _grow_red_highlight(
    frame: np.ndarray,
    mask: np.ndarray,
    face: tuple[int, int, int, int],
    dx: int,
    dy: int,
    skin: np.ndarray,
) -> None:
    """Peach hair shine sits beside darker red locks and outside the cheek."""
    h, w = frame.shape[:2]
    y_limit = min(h, face[3] + dy + 4)
    for _ in range(4):
        pending: list[tuple[int, int]] = []
        for y in range(0, y_limit):
            for x in range(w):
                if mask[y, x] or skin[y, x]:
                    continue
                if not _red_highlight(frame[y, x]):
                    continue
                if not _touches(mask, x, y):
                    continue
                pending.append((y, x))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True


def _grow_blonde_hair(
    frame: np.ndarray,
    mask: np.ndarray,
    face: tuple[int, int, int, int],
    dx: int,
    dy: int,
    skin: np.ndarray,
) -> None:
    """The ponytail shadow is darker than the gold test. Grow it from recolored hair."""
    h, w = frame.shape[:2]
    x_limit = min(w, face[0] + dx + 26)
    y_limit = min(h, face[3] + dy + 62)
    for _ in range(18):
        pending: list[tuple[int, int]] = []
        for y in range(0, y_limit):
            for x in range(0, x_limit):
                if mask[y, x] or skin[y, x]:
                    continue
                px = frame[y, x]
                if px[3] < 250:
                    continue
                r, g, b = int(px[0]), int(px[1]), int(px[2])
                light = lum(px)
                if light < 36 or light > 245:
                    continue
                if b > r - 4 or r < g - 4 or g < b - 8 or r - b < 18:
                    continue
                if not _touches(mask, x, y):
                    continue
                pending.append((y, x))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True


def _red_runs(frame: np.ndarray, y: int, x0: int, x1: int) -> list[list[int]]:
    xs = [x for x in range(max(0, x0), min(frame.shape[1], x1)) if is_red_hair(frame[y, x])]
    if not xs:
        return []
    groups = [[xs[0]]]
    for x in xs[1:]:
        if x <= groups[-1][-1] + 2:
            groups[-1].append(x)
        else:
            groups.append([x])
    return groups


def _extend_red_ponytail(
    frame: np.ndarray,
    mask: np.ndarray,
    face: tuple[int, int, int, int],
    dx: int,
    dy: int,
) -> None:
    """Ysolde's hair continues below the face box. The robe is the same red, so
    follow only the narrow back lock and leave the dress alone.
    """
    h, _w = frame.shape[:2]
    collar = min(h - 1, face[3] + dy + 2)
    band = mask[max(0, collar - 6) : collar + 1]
    _ys, xs = np.nonzero(band)
    if len(xs) == 0:
        return
    span0, span1 = int(xs.min()), int(min(int(xs.max()), int(xs.min()) + 28))
    for y in range(collar + 1, min(h, collar + 58)):
        groups = _red_runs(frame, y, span0 - 8, span1 + 10)
        chosen = None
        best = None
        mid = (span0 + span1) // 2
        for group in groups:
            if group[-1] - group[0] > 22:
                continue
            overlap = min(span1, group[-1]) - max(span0, group[0])
            if overlap < -2 and group[0] > span1 + 3:
                continue
            score = overlap * 4 - abs((group[0] + group[-1]) // 2 - mid)
            if best is None or score > best:
                best = score
                chosen = group
        if chosen is None:
            span0 -= 1
            span1 += 1
            continue
        for x in chosen:
            mask[y, x] = True
        span0, span1 = chosen[0], chosen[-1]


def _grow_red_shade(frame: np.ndarray, mask: np.ndarray, collar: int) -> None:
    """Hair outline is darker than the red test. The near-black rim stays above
    the collar so the robe hem keeps its own dark edge.
    """
    h, w = frame.shape[:2]
    for _ in range(4):
        pending: list[tuple[int, int]] = []
        ys, xs = np.nonzero(mask)
        if len(xs) == 0:
            return
        x_limit = int(xs.max()) + 2
        for y, x in zip(ys.tolist(), xs.tolist()):
            for ny in (y - 1, y, y + 1):
                for nx in (x - 1, x, x + 1):
                    if not (0 <= ny < h and 0 <= nx < w) or mask[ny, nx] or nx > x_limit:
                        continue
                    px = frame[ny, nx]
                    if px[3] < 250:
                        continue
                    r, g, b = int(px[0]), int(px[1]), int(px[2])
                    light = lum(px)
                    floor = 8 if ny <= collar else 18
                    if light < floor or light > 120:
                        continue
                    if r < g + 8 or r < b + 8 or b > r:
                        continue
                    pending.append((ny, nx))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True


def recolor_hair(frame: np.ndarray, mask: np.ndarray, mode: str | None) -> None:
    if not mode:
        return
    if mode == "dark":
        target = (46, 34, 28)
    elif mode == "black":
        # Near-black disappears on the combat field and on sheet previews.
        # Keep the mass dark, but leave enough value for the locks to read.
        target = (62, 56, 60)
    else:
        target = (220, 222, 228)
    ys, xs = np.nonzero(mask)
    for y, x in zip(ys.tolist(), xs.tolist()):
        ratio = lum(frame[y, x]) / 200.0
        ratio = min(1.2, max(0.32, ratio))
        frame[y, x, 0] = int(max(0, min(255, round(target[0] * ratio))))
        frame[y, x, 1] = int(max(0, min(255, round(target[1] * ratio))))
        frame[y, x, 2] = int(max(0, min(255, round(target[2] * ratio))))


def put(frame: np.ndarray, x: int, y: int, rgb: tuple[int, int, int]) -> None:
    h, w = frame.shape[:2]
    if 0 <= x < w and 0 <= y < h:
        frame[y, x] = (rgb[0], rgb[1], rgb[2], 255)


def stamp(frame: np.ndarray, origin: tuple[int, int], rows: list[str], pal: dict[str, tuple[int, int, int]]) -> None:
    ox, oy = origin
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in pal:
                put(frame, ox + x, oy + y, pal[ch])


def ear_palette(skin: tuple[int, int, int]) -> dict[str, tuple[int, int, int]]:
    return {
        "o": (max(16, skin[0] // 6), max(12, skin[1] // 7), max(10, skin[2] // 7)),
        "i": (min(255, skin[0] + 22), min(255, skin[1] + 14), min(255, skin[2] + 10)),
        "h": (min(255, skin[0] + 40), min(255, skin[1] + 28), min(255, skin[2] + 20)),
    }


def _mirror_rows(rows: list[str]) -> list[str]:
    return [row[::-1] for row in rows]


def face_front_right(frame: np.ndarray, face: np.ndarray) -> bool:
    """The nine source packs face right on every combat frame.

    Eye pixels sit outside the skin mask, and the cheek mass leans toward the
    hair, so a mask-only test puts the ear on the nose. These sheets never turn.
    """
    del frame, face
    return True


def face_anchor(face: np.ndarray, ear_y: int, front_right: bool) -> tuple[int, int] | None:
    h, w = face.shape
    component = _largest_mask(face)
    y0 = max(0, ear_y - 3)
    y1 = min(h, ear_y + 4)
    band = component[y0:y1]
    if band.any():
        ys, xs = np.nonzero(band)
        edge = int(xs.min()) if front_right else int(xs.max())
        return edge, ear_y
    ys, xs = np.nonzero(component)
    if len(xs) == 0:
        return None
    edge = int(xs.min()) if front_right else int(xs.max())
    return edge, int(np.median(ys))


def stamp_features(
    frame: np.ndarray,
    face: np.ndarray,
    ear_y: int,
    race: str,
    skin: tuple[int, int, int],
) -> None:
    front_right = face_front_right(frame, face)
    anchor = face_anchor(face, ear_y, front_right)
    if anchor is None:
        return
    edge, ay = anchor
    rows = ELF_EAR if race == "elf" else ORC_EAR
    if not front_right:
        rows = _mirror_rows(rows)
    width = len(rows[0])
    # Overlap the cheek by a few pixels so the ear stays seated when the head turns.
    ox = edge - width + 4 if front_right else edge - 3
    oy = ay - len(rows) // 2
    stamp(frame, (ox, oy), rows, ear_palette(skin))
    if race != "orc":
        return
    ys, xs = np.nonzero(face)
    if len(xs) == 0:
        return
    mouth_x = int(np.percentile(xs, 62 if front_right else 38))
    # Sit the tusks on the lower face, not on a stray chin pixel under the beard.
    mouth_y = int(np.percentile(ys, 82))
    pal = {"o": (72, 58, 36), "i": (236, 228, 204), "w": (252, 248, 236)}
    stamp(frame, (mouth_x - 3, mouth_y - 2), TUSK, pal)
    stamp(frame, (mouth_x + 1, mouth_y - 2), TUSK, pal)


def stamp_fur(frame: np.ndarray, face: np.ndarray) -> None:
    ys, xs = np.nonzero(face)
    if len(xs) == 0:
        return
    y0 = int(ys.max()) + 1
    x0 = int(xs.min()) - 1
    x1 = int(xs.max()) + 2
    h, w = frame.shape[:2]
    for y in range(y0, min(h, y0 + 4)):
        for x in range(max(0, x0), min(w, x1)):
            if frame[y, x, 3] < 200:
                continue
            if lum(frame[y, x]) > 220:
                continue
            shade = 244 if y < y0 + 2 else 220
            if (x + y) % 3 == 0:
                shade -= 14
            put(frame, x, y, (shade, shade, min(255, shade + 4)))


def _largest_mask(mask: np.ndarray) -> np.ndarray:
    h, w = mask.shape
    seen = np.zeros_like(mask)
    best: list[tuple[int, int]] = []
    ys, xs = np.nonzero(mask)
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
                if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True
                    stack.append((ny, nx))
        if len(cells) > len(best):
            best = cells
    keep = np.zeros_like(mask)
    for y, x in best:
        keep[y, x] = True
    return keep


def _components(mask: np.ndarray) -> list[list[tuple[int, int]]]:
    h, w = mask.shape
    seen = np.zeros_like(mask)
    out: list[list[tuple[int, int]]] = []
    ys, xs = np.nonzero(mask)
    for y, x in zip(ys.tolist(), xs.tolist()):
        if seen[y, x]:
            continue
        stack = [(y, x)]
        seen[y, x] = True
        cells = []
        while stack:
            cy, cx = stack.pop()
            cells.append((cy, cx))
            for ny in (cy - 1, cy, cy + 1):
                for nx in (cx - 1, cx, cx + 1):
                    if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        stack.append((ny, nx))
        out.append(cells)
    return out


def hand_mask(
    frame: np.ndarray,
    hand: dict,
    offset: tuple[int, int],
    hair: str | None,
    refs: list[np.ndarray],
    protect: str | None = None,
) -> np.ndarray:
    """Recolor the exposed hand inside a tracked box. Skip metal, cloth, and empty poses."""
    h, w = frame.shape[:2]
    hx, hy = offset
    x0, y0, x1, y1 = hand["box"]
    x0 = max(0, x0 + hx - 12)
    y0 = max(0, y0 + hy - 12)
    x1 = min(w, x1 + hx + 12)
    y1 = min(h, y1 + hy + 12)
    local = np.zeros((h, w), dtype=bool)
    for y in range(y0, y1):
        for x in range(x0, x1):
            px = frame[y, x]
            if is_skin(px, hair, protect) and (near_skin(px, refs, 130) or not refs):
                local[y, x] = True
    mask = np.zeros((h, w), dtype=bool)
    seed = _seed_on_frame(frame, hand["seed"][0] + hx, hand["seed"][1] + hy, hair, protect)
    for cells in _components(local):
        if not (6 <= len(cells) <= 160):
            continue
        sample = frame[cells[0][0], cells[0][1]]
        if is_metal(sample):
            continue
        if seed is not None:
            sx, sy = seed
            if any(abs(cx - sx) <= 10 and abs(cy - sy) <= 10 for cy, cx in cells):
                for cy, cx in cells:
                    mask[cy, cx] = True
                continue
        # Tracking drifted off the hand. Keep a compact skin blob still in the box.
        xs = [cx for _, cx in cells]
        ys = [cy for cy, _ in cells]
        if (max(xs) - min(xs) + 1) > 22 or (max(ys) - min(ys) + 1) > 22:
            continue
        for cy, cx in cells:
            mask[cy, cx] = True
    return mask


def leftover_skin(
    frame: np.ndarray,
    covered: np.ndarray,
    hair: str | None,
    refs: list[np.ndarray],
    protect: str | None = None,
) -> np.ndarray:
    """Catch raised hands and midriffs the idle boxes miss, without painting hair or gear."""
    h, w = frame.shape[:2]
    cand = np.zeros((h, w), dtype=bool)
    for y in range(h):
        for x in range(w):
            if covered[y, x]:
                continue
            px = frame[y, x]
            warm = is_skin(px, hair, protect) and near_skin(px, refs, 120)
            # Pale arm highlights match the beard color test, so they never
            # join the skin blob. Keep them when they are warm enough.
            pale = (
                protect == "beard"
                and _skin_highlight(px, hair, protect)
                and near_skin(px, refs, 140)
            )
            if warm or pale:
                cand[y, x] = True
    mask = np.zeros((h, w), dtype=bool)
    for cells in _components(cand):
        xs = [cx for _, cx in cells]
        ys = [cy for cy, _ in cells]
        bw = max(xs) - min(xs) + 1
        bh = max(ys) - min(ys) + 1
        # Idle hands stay small. A raised tank arm is one larger peach blob.
        compact = 8 <= len(cells) <= 160 and bw <= 26 and bh <= 26
        limb = 160 < len(cells) <= 420 and bw <= 42 and bh <= 42
        if not (compact or limb):
            continue
        lights = [lum(frame[cy, cx]) for cy, cx in cells]
        if float(np.median(lights)) < 120:
            continue
        for cy, cx in cells:
            mask[cy, cx] = True
        # Pale arm highlights sit next to the limb blob. Do not grow from small
        # hand specks, or the white beard picks up skin color.
        if limb:
            limb_mask = np.zeros_like(mask)
            for cy, cx in cells:
                limb_mask[cy, cx] = True
            _grow_skin_highlight(frame, limb_mask, covered, hair, refs, protect)
            mask |= limb_mask
    return mask


def _skin_highlight(px: np.ndarray, hair: str | None, protect: str | None) -> bool:
    """Pale arm or cheek highlight. White beard stays grayer and lower chroma."""
    if int(px[3]) < 250 or is_metal(px) or _hair_pixel(px, hair):
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    if lum(px) < 150 or b < 90:
        return False
    # White beard is pale and low-chroma. Arm highlights stay warmer.
    if protect == "beard" and is_white_beard(px):
        return False
    if min(r, g, b) >= 200 and chroma(px) <= 36:
        return False
    return r >= 170 and r >= g + 16 and r >= b + 24 and chroma(px) >= 42


def _grow_skin_highlight(
    frame: np.ndarray,
    mask: np.ndarray,
    covered: np.ndarray,
    hair: str | None,
    refs: list[np.ndarray],
    protect: str | None,
) -> None:
    """Fill pale highlights beside a recovered hand or arm. Beard and steel stay out."""
    h, w = mask.shape
    for _ in range(6):
        pending: list[tuple[int, int]] = []
        for y in range(h):
            for x in range(w):
                if mask[y, x] or covered[y, x]:
                    continue
                px = frame[y, x]
                if not _skin_highlight(px, hair, protect):
                    continue
                if refs and not near_skin(px, refs, 140):
                    continue
                if not _touches(mask, x, y):
                    continue
                pending.append((y, x))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True


def skin_masks(
    frame: np.ndarray,
    spec: dict,
    head: tuple[int, int],
    hands: list[tuple[int, int]],
) -> tuple[np.ndarray, np.ndarray]:
    dx, dy = head
    hair = spec.get("hair")
    protect = spec.get("protect")
    face = flood_skin(frame, spec["seeds"], spec["region"], dx, dy, hair, protect, spec["face"])
    refs = [frame[y, x, :3] for y, x in zip(*np.nonzero(face))]
    if not refs:
        refs = skin_refs(frame, spec["seeds"], dx, dy, hair, protect)
    else:
        # Keep a short palette so hand matching stays cheap.
        step = max(1, len(refs) // 24)
        refs = refs[::step]
    body = face.copy()
    # Human ears sit behind hair, so the cheek flood never reaches them.
    body |= _near_face_skin(frame, face, spec["face"], dx, dy, hair, protect)
    for hand, offset in zip(spec["hands"], hands):
        body |= hand_mask(frame, hand, offset, hair, refs, protect)
    body |= leftover_skin(frame, body, hair, refs, protect)
    return face, body


def _near_face_skin(
    frame: np.ndarray,
    face: np.ndarray,
    box: tuple[int, int, int, int],
    dx: int,
    dy: int,
    hair: str | None,
    protect: str | None,
) -> np.ndarray:
    """Recolor a detached ear or cheek island that still sits beside the face."""
    h, w = frame.shape[:2]
    x0 = max(0, box[0] + dx - 10)
    y0 = max(0, box[1] + dy - 6)
    x1 = min(w, box[2] + dx + 8)
    y1 = min(h, box[3] + dy + 6)
    cand = np.zeros((h, w), dtype=bool)
    for y in range(y0, y1):
        for x in range(x0, x1):
            if face[y, x]:
                continue
            px = frame[y, x]
            if _hair_pixel(px, hair) or _protected(px, protect) or is_eye_white(px):
                continue
            if is_skin(px, hair, protect) or _pale_warm(px):
                cand[y, x] = True
    mask = np.zeros((h, w), dtype=bool)
    for cells in _components(cand):
        if not (3 <= len(cells) <= 90):
            continue
        if not any(_near_mask(face, cx, cy, 10) for cy, cx in cells):
            continue
        for cy, cx in cells:
            mask[cy, cx] = True
    return mask


def _face_skin(
    skin: np.ndarray,
    face: tuple[int, int, int, int],
    dx: int,
    dy: int,
) -> np.ndarray:
    """Keep recovered cheek pixels inside the tracked face, off the hands."""
    h, w = skin.shape
    mask = np.zeros_like(skin)
    x0 = max(0, face[0] + dx - 8)
    y0 = max(0, face[1] + dy - 10)
    x1 = min(w, face[2] + dx + 6)
    y1 = min(h, face[3] + dy + 6)
    mask[y0:y1, x0:x1] = skin[y0:y1, x0:x1]
    return mask


def _tank_cheek(px: np.ndarray) -> bool:
    """Warm cheek under the goggles. Beard, brass, and goggle gold stay out."""
    if int(px[3]) < 250 or is_white_beard(px) or is_metal(px) or is_eye_white(px):
        return False
    if blocked_skin(px):
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    if b <= 100 and (g - b) >= 40 and (r - g) < 52:
        return False
    if lum(px) < 120 or b < 70:
        return False
    return r >= 160 and r >= g + 12 and r >= b + 22 and chroma(px) >= 28


def _tank_flesh(px: np.ndarray) -> bool:
    """Forehead and shaded cheek the brass rule skipped. Gold stays yellower."""
    if int(px[3]) < 250 or is_white_beard(px) or is_tank_beard(px) or is_eye_white(px):
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    light = lum(px)
    if light < 82 or light > 205:
        return False
    # Brass keeps green closer to red. Peach keeps a wider red lead.
    if g >= r - 34 and (g - b) >= 40:
        return False
    if b > 120:
        return False
    if is_metal(px) and not (r >= g + 40 and b <= 90):
        return False
    return r >= 140 and r >= g + 28 and r >= b + 42 and g <= 150


def _reclaim_tank_cheek(
    frame: np.ndarray,
    mask: np.ndarray,
    face: tuple[int, int, int, int],
    dx: int,
    dy: int,
) -> None:
    """Pull cheeks the old beard test kept, and the skin strip above the goggles."""
    h, w = mask.shape
    x0 = max(0, face[0] + dx - 8)
    y0 = max(0, face[1] + dy - 10)
    x1 = min(w, face[2] + dx + 6)
    y1 = min(h, face[3] + dy + 4)
    for _ in range(8):
        pending: list[tuple[int, int]] = []
        for y in range(y0, y1):
            for x in range(x0, x1):
                if mask[y, x] or not _tank_cheek(frame[y, x]):
                    continue
                if _near_mask(mask, x, y, 3):
                    pending.append((y, x))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True
    # Goggles split the forehead from the cheek flood. Take peach there directly.
    fy0 = max(0, face[1] + dy - 8)
    fy1 = min(h, face[1] + dy + 2)
    fx0 = max(0, face[0] + dx - 2)
    fx1 = min(w, face[2] + dx + 2)
    for y in range(fy0, fy1):
        for x in range(fx0, fx1):
            px = frame[y, x]
            if mask[y, x] or is_white_beard(px) or is_metal(px) or is_eye_white(px):
                continue
            if is_skin(px) or _tank_cheek(px) or _tank_flesh(px):
                mask[y, x] = True
    # Shaded cheeks sit under the beard line and fail the bright skin test.
    for _ in range(8):
        pending: list[tuple[int, int]] = []
        for y in range(y0, y1):
            for x in range(x0, x1):
                if mask[y, x] or not _tank_flesh(frame[y, x]):
                    continue
                if _near_mask(mask, x, y, 2):
                    pending.append((y, x))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True


def _drop_white_beard(frame: np.ndarray, mask: np.ndarray) -> None:
    ys, xs = np.nonzero(mask)
    for y, x in zip(ys.tolist(), xs.tolist()):
        if is_white_beard(frame[y, x]):
            mask[y, x] = False


def _restore_white_beard(src: np.ndarray, out: np.ndarray) -> None:
    """Put cool beard pixels back after the skin pass. Tusks stamp on top later."""
    h, w = src.shape[:2]
    for y in range(h):
        for x in range(w):
            if is_white_beard(src[y, x]):
                out[y, x] = src[y, x]


def _theo_cheek(px: np.ndarray) -> bool:
    """Bright cheek and shaded jaw. Brown hair stays darker and less blue."""
    if int(px[3]) < 250 or is_eye_white(px) or blocked_skin(px):
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    light = lum(px)
    if light >= 148 and g >= 142 and b >= 98 and r >= g + 16:
        return True
    if light < 112 or light > 190:
        return False
    if b < 52 or g < 96:
        return False
    return r >= g + 22 and r >= b + 36 and chroma(px) >= 48


def _theo_jaw(px: np.ndarray) -> bool:
    """Lower jaw and neck. Crown hair sits above this band and stays browner."""
    if int(px[3]) < 250 or is_eye_white(px):
        return False
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    light = lum(px)
    if light < 88 or light > 190:
        return False
    if min(r, g, b) >= 170:
        return False
    # Pink scarf keeps more blue than green. Collar stays pale.
    if b > 80 or g < 70 or g > 112:
        return False
    if b > g + 4:
        return False
    return r >= g + 28 and r >= b + 48 and chroma(px) >= 50


def _reclaim_theo_cheek(
    frame: np.ndarray,
    mask: np.ndarray,
    face: tuple[int, int, int, int],
    dx: int,
    dy: int,
) -> None:
    """Grow the jaw and cheek that the brown-hair test left peach."""
    h, w = mask.shape
    x0 = max(0, face[0] + dx - 2)
    y0 = max(0, face[1] + dy - 2)
    x1 = min(w, face[2] + dx + 2)
    y1 = min(h, face[3] + dy + 6)
    for _ in range(10):
        pending: list[tuple[int, int]] = []
        for y in range(y0, y1):
            for x in range(x0, x1):
                if mask[y, x] or not _theo_cheek(frame[y, x]):
                    continue
                if _near_mask(mask, x, y, 2):
                    pending.append((y, x))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True
    # Jaw pixels share the brown-hair hue. Keep the search below the cheek so
    # the crown does not pick up the racial skin.
    jaw_y0 = max(0, face[1] + dy + 14)
    jaw_y1 = min(h, face[3] + dy + 8)
    jaw_x0 = max(0, face[0] + dx + 1)
    jaw_x1 = min(w, face[2] + dx + 3)
    for _ in range(8):
        pending = []
        for y in range(jaw_y0, jaw_y1):
            for x in range(jaw_x0, jaw_x1):
                if mask[y, x] or not _theo_jaw(frame[y, x]):
                    continue
                if _near_mask(mask, x, y, 2):
                    pending.append((y, x))
        if not pending:
            break
        for y, x in pending:
            mask[y, x] = True


def build_kit(look_id: str, cache: dict) -> None:
    source_name, race, skin, hair = KITS[look_id]
    spec = SOURCES[source_name]
    frames = [load(spec["dir"] / f"combat_{i:02d}.png") for i in range(8)]
    if source_name not in cache:
        tracked = track(frames, spec["box"])
        for fi, delta in OFFSET_OVERRIDE.get(source_name, {}).items():
            tracked[fi] = delta
        hand_tracks = [track(frames, hand["box"], radius=22) for hand in spec["hands"]]
        cache[source_name] = (tracked, hand_tracks)
    offsets, hand_tracks = cache[source_name]
    dest = OUT / look_id
    dest.mkdir(parents=True, exist_ok=True)
    counts = []
    for i, frame in enumerate(frames):
        dx, dy = offsets[i]
        hand_off = [hand_tracks[h][i] for h in range(len(hand_tracks))]
        out = frame.copy()
        face_mask, skin_mask = skin_masks(frame, spec, (dx, dy), hand_off)
        if spec.get("protect") == "beard":
            _reclaim_tank_cheek(frame, skin_mask, spec["face"], dx, dy)
            _drop_white_beard(frame, skin_mask)
            face_mask |= _face_skin(skin_mask, spec["face"], dx, dy)
        elif spec.get("protect") == "brown":
            _reclaim_theo_cheek(frame, skin_mask, spec["face"], dx, dy)
            face_mask |= _face_skin(skin_mask, spec["face"], dx, dy)
        blocked = hair_mask(frame, spec["hair"], spec["face"], dx, dy, face_mask)
        skin_mask &= ~blocked
        recolor_hair(out, blocked, "silver" if hair == "silver_fur" else hair)
        recolor_mask(out, skin_mask, skin)
        if spec.get("protect") == "beard":
            _restore_white_beard(frame, out)
        stamp_features(out, face_mask, spec["ear_y"] + dy, race, skin)
        if hair == "silver_fur":
            stamp_fur(out, face_mask)
            if race == "orc":
                # Tusks sit on the jaw; redraw them over the fur collar.
                stamp_features(out, face_mask, spec["ear_y"] + dy, race, skin)
        alpha = out[:, :, 3]
        out[:, :, 3] = np.where(alpha >= 128, 255, 0).astype(np.uint8)
        Image.fromarray(out).save(dest / f"combat_{i:02d}.png")
        counts.append(int(skin_mask.sum()))
    print(f"{look_id:18} {source_name:7} head={offsets} skin={counts}")


def main() -> None:
    widths = {len(r) for r in ELF_EAR}
    if len(widths) != 1:
        raise SystemExit(f"elf ear rows differ: {widths}")
    widths = {len(r) for r in ORC_EAR}
    if len(widths) != 1:
        raise SystemExit(f"orc ear rows differ: {widths}")
    OUT.mkdir(parents=True, exist_ok=True)
    cache: dict = {}
    for look_id in KITS:
        build_kit(look_id, cache)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
