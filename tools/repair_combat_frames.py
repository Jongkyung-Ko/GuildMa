#!/usr/bin/env python3
"""Repair combat frames that were sliced through their neighbours.

The generated strips were cut at fixed columns, so a staff flame, cape or ponytail often
ended up in the next (or previous) frame. Frames were then centred with that stray piece
included, which pushed the body sideways during attacks.

For every pack this tool
  1. moves each stray piece back to the frame it was cut from (SEAMS),
  2. drops leftover specks and rounds off cuts whose other half no longer exists (CAPS),
  3. pins the feet of all eight frames to the same column as frame 0.

Input is read from SOURCE_REV, never from the working tree, so it can be re-run safely.
    python3 tools/repair_combat_frames.py
"""
import io
import subprocess
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[1]
CHARS = "assets/sprites/characters"
SOURCE_REV = "0a2ebaa"
SOLID = 8

# seam i -> (owner, dy). Seam i joins frame i and i+1.
#   "L": the piece on the left of frame i+1 belongs to frame i.
#   "R": the piece on the right of frame i belongs to frame i+1.
# dy: row in frame i+1 minus row in frame i for the same source pixel.
SEAMS = {
    "mage": {5: ("R", 0), 6: ("R", 0)},
    "lord": {5: ("R", 0), 6: ("R", 1)},
    "dps_soren": {2: ("R", -2), 5: ("L", 0), 6: ("L", 0)},
    "dps_voss": {2: ("R", -1), 6: ("L", 1)},
    "healer_lune": {4: ("L", -2), 5: ("L", -4), 6: ("L", -1)},
    "healer_mira": {4: ("L", -1), 5: ("L", -1), 6: ("L", -1)},
    "healer_theo": {5: ("L", 0)},
    "mage_quill": {0: ("L", 0), 1: ("L", 0), 2: ("L", -1), 3: ("L", -3), 4: ("L", -2), 5: ("L", -1), 6: ("L", 0)},
    "mage_ysolde": {0: ("L", -3), 2: ("L", 0), 3: ("L", -1), 4: ("L", 0), 5: ("L", 1), 6: ("L", -2)},
    "tank_hilda": {5: ("L", 2), 6: ("L", -1)},
    "tank_orin": {0: ("R", 1), 1: ("R", -4), 2: ("R", -4), 3: ("R", 0), 4: ("L", 1)},
}
# Cuts with no surviving other half: frame -> [(side, columns to grow, top row, bottom row)].
CAPS = {
    "mage_nia": {1: [("right", 4, 20, 50)], 2: [("right", 11, 2, 38)], 3: [("right", 11, 2, 38)],
                 4: [("right", 9, 38, 95)], 5: [("right", 9, 38, 95)], 6: [("right", 5, 34, 66)], 7: [("right", 3, 28, 66)]},
    "dps_nera": {6: [("right", 8, 40, 86)]},
    "healer_theo": {6: [("right", 5, 50, 74), ("right", 3, 12, 24)]},
}
# Cuts completed from another frame of the same pack in the same pose:
# frame -> (side, source frame, top row, bottom row).
BORROW = {
    "dps_voss": {1: ("left", 3, 52, 104), 2: ("left", 3, 52, 104), 4: ("left", 6, 50, 92), 5: ("left", 6, 50, 92)},
    "dps_nera": {7: ("right", 0, 50, 80)},
    "tank_bram": {3: ("left", 2, 40, 90), 4: ("left", 2, 40, 90)},
    "dps_soren": {2: ("left", 3, 62, 102), 4: ("left", 5, 62, 104)},
}
# Race lords were recoloured after the slicing, so the cut-off hair tips kept the human colour.
RECOLOUR = {"lord"}
# Frame 1 was drawn with other hair, or without the staff, shield, hammer or with a new scarf. It is the second idle
# frame, so it becomes frame 0 breathing out: everything above this row sinks one pixel.
BREATH = {"dps_soren": 66, "mage_quill": 70, "mage_ysolde": 70,
          "tank_bram": 66, "tank_hilda": 66, "tank_orin": 70, "dps_voss": 66}
# Standing pose taken from frame 1: frame 0 was the only picture without the red scarf.
STAND_FROM = {"dps_voss": 1}
# Gear carried in idle but missing from walk, hit and recovery frames. Positions are those of the
# finished (pinned) frames: target -> [(source, dx, dy, outline of the gear, box cleared first)].
SHIELD_BRAM = [(101, 56), (122, 56), (122, 97), (101, 97)]
SHIELD_HILDA = [(98, 57), (109, 51), (120, 57), (120, 75), (110, 92), (106, 91), (98, 76)]
SWORD_HILDA = [(66, 84), (75, 73), (81, 74), (108, 98), (105, 103), (100, 101), (77, 89), (69, 94)]
HAMMER_ORIN = [(97, 62), (122, 62), (122, 95), (100, 95), (100, 84), (97, 84)]
EDGE_ORIN = [(94, 72), (122, 72), (122, 90), (94, 90)]
GEAR = {
    "tank_bram": {2: [(0, 2, 0, SHIELD_BRAM, (102, 56, 122, 86))], 3: [(0, 2, -1, SHIELD_BRAM, (102, 56, 122, 86))],
                  6: [(0, 2, 2, SHIELD_BRAM, (102, 56, 122, 86))]},
    "tank_hilda": {2: [(0, 0, 0, SHIELD_HILDA, None)], 3: [(2, -1, 1, SWORD_HILDA, None), (0, 1, 0, SHIELD_HILDA, None)],
                   7: [(0, 0, 3, SHIELD_HILDA, None)]},
    "tank_orin": {2: [(0, 0, 0, HAMMER_ORIN, (97, 58, 122, 90))], 3: [(0, 1, 0, EDGE_ORIN, (94, 72, 122, 90)), (0, 1, 0, HAMMER_ORIN, (97, 58, 122, 90))],
                  7: [(0, 0, 1, HAMMER_ORIN, (97, 58, 122, 90))]},
}
# Single pixels tidied last: frame -> [(x, y, colour or None to erase)].
TOUCH_UP = {
    "tank_orin": {2: [(97, 90, None), (98, 90, None)], 3: [(98, 90, None), (99, 90, None), (100, 90, None)]},
    "tank_bram": {2: [(104, 87, (45, 28, 20)), (104, 88, (45, 28, 20)), (105, 90, (45, 28, 20))]},
}
# A hole in the hood, filled from the same spot of the previous frame: frame -> (x0, x1, y0, y1).
HOLES = {"healer": {5: (100, 118, 14, 36)}}
# Magenta backdrop left under the feet.
FLOOR_LINE = {"healer_theo"}
# Ear and tusks painted on the raised arm instead of the face: frame -> (x0, x1, y0, y1).
MISPAINT = {"elf_tank_heavy": {5: [(44, 66, 56, 74), (62, 76, 58, 74)]},
            "orc_tank_heavy": {5: [(44, 66, 56, 74), (62, 76, 58, 74)]}}
# Slivers of a neighbour that sit too close to the body for drop_specks().
SLIVERS = {"tank_orin": {6}}
# Horizontal shifts set by hand where a weapon or shield on the ground would be read as a foot.
PINS = {
    "tank": {i: 0 for i in range(8)},
    "lord": {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 4, 7: 4},
    "tank_orin": {6: -8},
    "dps": {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: -22},
    "healer": {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: -13, 7: -13},
}
# Own sparkles that sit on the left of the body and must stay.
KEEP_LEFT = {"healer_theo": {6}}

# Race kits are recolours of a human pack with the same slicing.
KITS = {
    "elf_dps_blade": "dps_nera", "orc_dps_blade": "dps_voss",
    "elf_healer_elder": "healer_theo", "orc_healer_elder": "healer_theo",
    "elf_healer_light": "healer_lune", "orc_healer_light": "healer_lune",
    "elf_lord_crown": "lord", "elf_lord_fur": "lord", "orc_lord_crown": "lord", "orc_lord_fur": "lord",
    "elf_mage_adept": "mage_ysolde", "orc_mage_adept": "mage_ysolde",
    "elf_mage_elder": "mage_quill", "orc_mage_elder": "mage_quill",
    "elf_tank_guard": "tank_hilda", "orc_tank_guard": "tank_hilda",
    "elf_tank_heavy": "tank", "orc_tank_heavy": "tank",
}
DRAFTS = ["dps_nera", "dps_soren", "dps_voss", "healer_lune", "healer_mira", "healer_theo",
          "mage_nia", "mage_quill", "mage_ysolde", "tank_bram", "tank_hilda", "tank_orin"]


def packs():
    for job in ("lord", "mage", "tank", "dps", "healer"):
        yield f"{CHARS}/{job}", job
    for who in DRAFTS:
        yield f"{CHARS}/motion_drafts/{who}", who
    for kit, human in KITS.items():
        yield f"{CHARS}/look_kits/{kit}", human


def source(path):
    return subprocess.run(["git", "show", f"{SOURCE_REV}:{path}"], cwd=ROOT, check=True, capture_output=True).stdout


def load(path):
    return np.array(Image.open(io.BytesIO(source(path))).convert("RGBA"))


def visible(frame):
    return np.where(frame[..., 3:] > SOLID, frame, 0)


def split(frame):
    """Body mask, and the other components as (mask, x0, x1)."""
    solid = frame[..., 3] > SOLID
    labels, n = ndimage.label(solid, np.ones((3, 3)))
    sizes = ndimage.sum(solid, labels, range(1, n + 1))
    body = int(np.argmax(sizes)) + 1
    rest = []
    for k in range(1, n + 1):
        if k != body:
            m = labels == k
            xs = np.where(m.any(0))[0]
            rest.append((m, xs[0], xs[-1]))
    return labels == body, rest


def foot_x(body):
    ys, xs = np.where(body)
    band = max(6, int((ys.max() - ys.min() + 1) * 0.18))
    return float(xs[ys >= ys.max() - band + 1].mean())


def shifted(frame, mask, dx, dy):
    h, w = mask.shape
    ys, xs = np.where(mask)
    ty, tx = ys + dy, xs + dx
    ok = (ty >= 0) & (ty < h) & (tx >= 0) & (tx < w)
    out = np.zeros_like(frame)
    out[ty[ok], tx[ok]] = frame[ys[ok], xs[ok]]
    return out, int((~ok).sum())


def over(dst, src):
    """Lay src under dst: the frame's own pixels win."""
    take = (dst[..., 3] <= SOLID) & (src[..., 3] > SOLID)
    dst[take] = src[take]


def cap(frame, side, grow, y0, y1):
    """Continue a straight cut by mirroring a few columns inside a rounded outline."""
    img = frame if side == "right" else frame[:, ::-1]
    solid = img[y0:y1 + 1, :, 3] > SOLID
    edge = np.where(solid.any(0))[0][-1]
    ys = np.where(solid[:, edge])[0] + y0
    mid, half = (ys[0] + ys[-1]) / 2.0, (ys[-1] - ys[0] + 1) / 2.0
    for c in range(1, grow + 1):
        keep = half * np.sqrt(1.0 - (c / (grow + 0.1)) ** 2)
        for y in range(ys[0], ys[-1] + 1):
            if abs(y - mid) <= keep and edge + c < img.shape[1] and img[y, edge + c, 3] <= SOLID:
                img[y, edge + c] = img[y, edge + 1 - c]


def drop_specks(frame):
    """Remove crumbs left by the slicing that float far away from everything else."""
    solid = frame[..., 3] > SOLID
    labels, n = ndimage.label(solid, np.ones((3, 3)))
    sizes = ndimage.sum(solid, labels, range(1, n + 1))
    big = np.isin(labels, [k + 1 for k in range(n) if sizes[k] >= 20])
    gap = ndimage.distance_transform_edt(~big)
    for k in range(n):
        m = labels == k + 1
        if sizes[k] < 20 and gap[m].min() > 14:
            frame[m] = 0


def borrow(frame, source, side, y0, y1):
    """Fill what lies beyond a straight cut from the best matching spot of another frame."""
    a = frame.astype(int) if side == "right" else frame[:, ::-1].astype(int)
    b = source.astype(int) if side == "right" else source[:, ::-1].astype(int)
    edge = np.where((a[y0:y1 + 1, :, 3] > SOLID).any(0))[0][-1]
    want = a[y0:y1 + 1, edge - 5:edge + 1]
    best = None
    for dy in range(-12, 13):
        for dx in range(-25, 26):
            x, y = edge - 5 + dx, y0 + dy
            if y < 0 or y1 + dy >= b.shape[0]:
                continue
            got = b[y:y1 + dy + 1, x:x + 6]
            err = np.abs(got - want).mean() + 0.2 * (abs(dx) + abs(dy))
            if best is None or err < best[0]:
                best = (err, dx, dy)
    _, dx, dy = best
    view = frame if side == "right" else frame[:, ::-1]
    for y in range(y0, y1 + 1):
        for x in range(edge + 1, view.shape[1]):
            if x + dx < b.shape[1] and b[y + dy, x + dx, 3] > SOLID:
                view[y, x] = b[y + dy, x + dx]


def luma(rgb):
    return rgb[..., :3].astype(int) @ np.array([3, 6, 1]) / 10.0


def match_colours(kit_frame, human_frame, added):
    """Give hair joined to a recoloured lord the shades its own hair uses nearby.

    The cape below row 74 was never recoloured, so joined cape pieces already match."""
    added = added.copy()
    added[74:] = False
    changed = np.abs(kit_frame[..., :3].astype(int) - human_frame[..., :3].astype(int)).sum(-1) > 40
    near = (human_frame[..., 3] > SOLID) & ~added & changed & (ndimage.distance_transform_edt(~added) <= 16)
    spread = kit_frame[..., :3].max(-1).astype(int) - kit_frame[..., :3].min(-1)
    near &= spread < 40
    if not added.any() or not near.any():
        return
    keys, values = luma(human_frame[near]), kit_frame[near]
    for y, x in zip(*np.where(added)):
        kit_frame[y, x, :3] = values[int(np.argmin(np.abs(keys - luma(human_frame[y, x])))), :3]


def breathe(frame, waist):
    out = frame.copy()
    out[1:waist + 1] = frame[:waist]
    out[0] = 0
    return out


def fill_hole(frame, other, box):
    """Copy only the missing pixels inside box from the best aligned spot of another frame."""
    x0, x1, y0, y1 = box
    want = frame[y0 - 2:y1 + 6, x0 - 8:x1 + 8].astype(int)
    solid = want[..., 3:] > SOLID
    best = None
    for dy in range(-6, 7):
        for dx in range(-10, 11):
            got = other[y0 - 2 + dy:y1 + 6 + dy, x0 - 8 + dx:x1 + 8 + dx].astype(int)
            err = (np.abs(got - want) * solid).sum()
            if best is None or err < best[0]:
                best = (err, dx, dy)
    _, dx, dy = best
    for y in range(y0, y1):
        for x in range(x0, x1):
            if frame[y, x, 3] <= SOLID and other[y + dy, x + dx, 3] > SOLID:
                frame[y, x] = other[y + dy, x + dx]


def add_gear(frame, source_frame, dx, dy, outline, clear):
    """Put a piece of gear from another frame on top, after removing the empty hand it replaces."""
    h, w = frame.shape[:2]
    area = Image.new("1", (w, h))
    ImageDraw.Draw(area).polygon(outline, fill=1)
    piece = np.array(area) & (source_frame[..., 3] > SOLID)
    moved, _ = shifted(source_frame, piece, dx, dy)
    if clear:
        x0, y0, x1, y1 = clear
        frame[y0 + dy:y1 + dy, x0 + dx:x1 + dx] = 0
        over(frame, moved)
    else:
        take = moved[..., 3] > SOLID
        frame[take] = moved[take]


def drop_floor_line(frame):
    ys = np.where((frame[..., 3] > SOLID).any(1))[0]
    for y in range(ys[-1] - 3, ys[-1] + 1):
        r, g, b = (frame[y, :, c].astype(int) for c in range(3))
        frame[y, (r - g > 60) & (b - g > 30)] = 0


def unpaint(kit_frame, human_frame, boxes):
    """Recolour boxes from the human art with the kit's own colours around them."""
    inside = np.zeros(kit_frame.shape[:2], bool)
    for x0, x1, y0, y1 in boxes:
        inside[y0:y1, x0:x1] = True
    solid = human_frame[..., 3] > SOLID
    ring = solid & ~inside
    # Skin only: the white beard is too close to lit skin in the human art.
    tint = kit_frame[..., :3].max(-1).astype(int) - kit_frame[..., :3].min(-1)
    ring &= tint > 45
    keys, values = human_frame[ring][:, :3].astype(int), kit_frame[ring]
    for y, x in zip(*np.where(inside & solid)):
        gap = np.abs(keys - human_frame[y, x, :3].astype(int)).sum(1)
        order = np.argsort(gap)[:9]
        kit_frame[y, x, :3] = np.median(values[order][:, :3], axis=0)


def repair(frames, recipe, human=None, pack=""):
    seams = SEAMS.get(recipe, {})
    parts = [split(f) for f in frames]
    edges = []
    for f in frames:
        xs = np.where((f[..., 3] > SOLID).any(0))[0]
        edges.append((int(xs[0]), int(xs[-1])))
    out, lost = [], 0
    for i, f in enumerate(frames):
        body, rest = parts[i]
        centre = np.where(body)[1].mean()
        new = np.zeros_like(f)
        new[body] = f[body]
        for m, x0, x1 in rest:
            if i in SLIVERS.get(recipe, ()) and m.sum() < 12:
                continue
            left = (x0 + x1) / 2.0 < centre
            if left and i - 1 in seams and seams[i - 1][0] == "L":
                if not (i in KEEP_LEFT.get(recipe, ()) and x0 > edges[i][0]):
                    continue
            if not left and i in seams and seams[i][0] == "R" and x1 >= edges[i][1] - 45:
                continue
            new[m] = f[m]
        if i in seams and seams[i][0] == "L" and i + 1 < 8:
            g, dy = frames[i + 1], seams[i][1]
            gc = np.where(parts[i + 1][0])[1].mean()
            for m, x0, x1 in parts[i + 1][1]:
                if (x0 + x1) / 2.0 < gc and not (i + 1 in KEEP_LEFT.get(recipe, ()) and x0 > edges[i + 1][0]):
                    s, bad = shifted(g, m, edges[i][1] + 1 - edges[i + 1][0], -dy)
                    lost += bad
                    over(new, s)
        if i - 1 in seams and seams[i - 1][0] == "R":
            g, dy = frames[i - 1], seams[i - 1][1]
            gc = np.where(parts[i - 1][0])[1].mean()
            for m, x0, x1 in parts[i - 1][1]:
                if (x0 + x1) / 2.0 > gc and x1 >= edges[i - 1][1] - 45:
                    s, bad = shifted(g, m, edges[i][0] - 1 - edges[i - 1][1], dy)
                    lost += bad
                    over(new, s)
        for side, grow, y0, y1 in CAPS.get(recipe, {}).get(i, ()):
            cap(new, side, grow, y0, y1)
        drop_specks(new)
        if human is not None and recipe in RECOLOUR:
            added = (new[..., 3] > SOLID) & (f[..., 3] <= SOLID)
            match_colours(new, human[i], added)
        out.append(new)
    for i, (side, src, y0, y1) in BORROW.get(recipe, {}).items():
        borrow(out[i], out[src], side, y0, y1)
    for i, box in HOLES.get(recipe, {}).items():
        fill_hole(out[i], out[i - 1], box)
    if human is not None:
        for i, boxes in MISPAINT.get(pack, {}).items():
            unpaint(out[i], human[i], boxes)
        if recipe == "healer_theo":
            # The skin recolour also tinted a sparkle.
            loose = ~split(out[6])[0] & (human[6][..., 3] > SOLID)
            out[6][loose] = human[6][loose]
    stand = out[0].copy()
    if recipe in FLOOR_LINE:
        drop_floor_line(stand)
    anchor = foot_x(split(stand)[0])
    if recipe in STAND_FROM:
        out[0] = out[STAND_FROM[recipe]].copy()
    if recipe in BREATH:
        out[1] = breathe(out[0], BREATH[recipe])
    joined = [f.copy() for f in out]
    if recipe in FLOOR_LINE:
        for f in out:
            drop_floor_line(f)
    moved = []
    for i, f in enumerate(out):
        dx = PINS.get(recipe, {}).get(i, int(round(anchor - foot_x(split(f)[0]))))
        pinned, bad = shifted(f, f[..., 3] > 0, dx, 0)
        lost += bad
        out[i] = pinned
        moved.append(dx)
    bare = [f.copy() for f in out]
    for i, pieces in GEAR.get(recipe, {}).items():
        for src, dx, dy, outline, clear in pieces:
            add_gear(out[i], bare[src], dx, dy, outline, clear)
    for i, pixels in TOUCH_UP.get(recipe, {}).items():
        for x, y, colour in pixels:
            out[i][y, x] = (0, 0, 0, 0) if colour is None else (*colour, 255)
    return out, moved, lost, joined


def main():
    human = {}
    for folder, recipe in packs():
        frames = [load(f"{folder}/combat_{i:02d}.png") for i in range(8)]
        fixed, moved, lost, joined = repair(frames, recipe, human.get(recipe), folder.split("/")[-1])
        human.setdefault(recipe, joined)
        for i, f in enumerate(fixed):
            path = f"{folder}/combat_{i:02d}.png"
            if np.array_equal(visible(f), visible(frames[i])):
                (ROOT / path).write_bytes(source(path))
            else:
                Image.fromarray(f).save(ROOT / path, optimize=True)
        strip = ROOT / folder / "sheet.png"
        if recipe != folder.split("/")[-1] or "motion_drafts" in folder:
            if strip.exists():
                Image.fromarray(np.concatenate(fixed, axis=1)).save(strip, optimize=True)
        print(f"{folder.split('/')[-1]:18s} dx={moved} clipped={lost}")


if __name__ == "__main__":
    main()
