#!/usr/bin/env python3
"""Build the motion maps for the living village backgrounds.

For every plate assets/backgrounds/villages/<id>.webp this writes
  assets/effects/town/life/<id>.png   R = sway in the wind, G = water, B = light that flickers
  data/world/town_life.json                   points where ore, lava or stars glint
All coordinates below are on the 1280x720 design plate. Needs: pip install pillow numpy opencv-python-headless.
"""
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
VILLAGES = ROOT / "assets/backgrounds/villages"
LIFE = ROOT / "assets/effects/town/life"
SIZE = (640, 360)

# Tree crowns: center x, y, radius x, y. They bend most at the top.
TREES = [
    (250, 155, 84, 70), (43, 245, 46, 62), (373, 312, 34, 34), (448, 480, 55, 56), (375, 550, 40, 62),
    (770, 285, 26, 40), (867, 145, 46, 44), (737, 165, 22, 40), (773, 170, 20, 36), (803, 165, 18, 34),
    (1082, 215, 36, 40), (1005, 165, 25, 38), (1185, 200, 18, 32), (1132, 200, 18, 35), (980, 364, 40, 40),
    (1258, 315, 62, 76), (1227, 405, 22, 30), (808, 430, 19, 22), (723, 640, 44, 60), (813, 645, 45, 64),
    (75, 675, 32, 44), (355, 688, 44, 34), (575, 698, 52, 38), (645, 690, 32, 38), (870, 698, 32, 32),
    (980, 688, 60, 42), (42, 90, 26, 55), (138, 70, 20, 40), (180, 72, 20, 36), (273, 45, 32, 48),
    (10, 160, 30, 60), (935, 552, 22, 32),
]
# Cloth: left, top, right, bottom. It hangs still at the top and swings at the hem.
FLAGS = [
    (523, 200, 551, 278), (553, 196, 603, 262), (605, 200, 632, 278), (223, 625, 258, 698), (463, 602, 500, 682),
    (596, 578, 632, 655), (858, 570, 893, 646), (1205, 545, 1232, 610), (806, 188, 846, 210),
]
MOON_TREES = [
    (240, 205, 84, 74), (48, 290, 52, 64), (783, 170, 72, 72), (1035, 225, 62, 64), (887, 232, 32, 34),
    (380, 375, 30, 34), (450, 515, 57, 58), (367, 580, 38, 62), (975, 412, 40, 40), (1258, 385, 62, 74),
    (797, 468, 18, 22), (715, 660, 40, 54), (815, 665, 42, 54), (570, 690, 45, 32), (755, 325, 26, 38),
    (1007, 675, 20, 35), (932, 580, 22, 32),
]
STONE_TREES = [
    (318, 205, 62, 58), (112, 262, 22, 36), (388, 180, 22, 36), (1160, 360, 52, 78), (933, 380, 28, 40),
    (487, 490, 47, 50), (420, 530, 36, 52), (430, 340, 26, 42), (750, 200, 20, 40), (803, 190, 18, 34),
    (858, 195, 30, 42), (952, 210, 16, 35), (1020, 245, 28, 46), (457, 655, 42, 58), (345, 675, 36, 46),
    (258, 680, 30, 42), (783, 610, 42, 54), (725, 625, 16, 36), (1190, 615, 36, 56), (938, 625, 18, 32),
    (895, 632, 18, 32),
]
# Houses and other solid things. Trees behind them must not drag them along.
SOLID = [
    [(48, 158), (128, 141), (174, 141), (174, 188), (228, 200), (270, 253), (270, 340), (70, 350), (70, 218)],
    [(332, 250), (340, 138), (362, 122), (440, 126), (476, 15), (592, 66), (702, 118), (738, 128), (754, 240), (750, 312), (332, 326)],
    [(270, 243), (310, 226), (360, 260), (348, 322), (272, 327)],
    [(1008, 312), (1120, 220), (1180, 210), (1196, 200), (1244, 200), (1244, 256), (1206, 262), (1206, 422), (1012, 412)],
    [(272, 534), (334, 534), (334, 612), (272, 612)],
    [(1096, 100), (1130, 86), (1222, 86), (1222, 190), (1140, 190)],
]
# These stand before the houses, so nothing solid is cut out of them.
IN_FRONT = {(373, 312), (770, 285), (380, 375), (430, 340), (755, 325), (750, 200)}
CHERRY = {(250, 155), (240, 205)}
# Leaves can be told from stone by colour here. Elsewhere the crowns are only drawn in a little.
LEAFY = {"elderwood", "mistfall", "abyssgate", "moonshadow"}
# Bare branches show the wall behind them, so only trees on open ground move, and less.
BARE = {"deadcrown", "demonfall", "gravehall"}
BARE_KEEP = {(43, 245), (373, 312), (448, 480), (375, 550), (980, 364), (1258, 315), (1227, 405), (808, 430)}
# Same fit as ART_FIT in town_screen.gd.
FIT = {
    "abyssgate": ((0.956, 0.951), (30, 58)),
    "moonshadow": ((0.975, 0.931), (9, 75)),
    "stoneguard": ((0.838, 0.867), (112, 64)),
}
# Basin water: center and radius.
POOL = {
    "": (652, 434, 51, 16),
    "abyssgate": (657, 471, 50, 15),
    "moonshadow": (644, 476, 48, 15),
    "stoneguard": (669, 439, 47, 15),
}
GLINTS = {"abyssgate": 46, "demonfall": 34, "deadcrown": 18, "moonshadow": 40}


def soft(mask, sigma):
    return cv2.GaussianBlur(mask.astype(np.float32), (0, 0), sigma)


def solid_mask(polygons, fit):
    (sx, sy), (ox, oy) = fit
    out = np.zeros((SIZE[1], SIZE[0]), np.uint8)
    for poly in polygons:
        pts = [((x * sx + ox) / 2, (y * sy + oy) / 2) for x, y in poly]
        cv2.fillPoly(out, [np.array(pts, np.float32).round().astype(np.int32)], 1)
    return out.astype(bool)


def leaf_mask(rgb, blossom, night):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    if blossom:
        leaf = (r > g * 1.35) & (b > g * 1.2) & (r > 0.3)
    else:
        leaf = (g > r * 1.06) & (g > b * (0.6 if night else 0.86))
    leaf = leaf.astype(np.uint8)
    leaf = cv2.morphologyEx(leaf, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    leaf = cv2.morphologyEx(leaf, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    return leaf.astype(np.float32)


def sway_map(name, rgb, xx, yy):
    fit = FIT.get(name, ((1, 1), (0, 0)))
    (sx, sy), (ox, oy) = fit
    own = {"moonshadow": MOON_TREES, "stoneguard": STONE_TREES}.get(name)
    solid = solid_mask(SOLID, fit)
    night = name in ("abyssgate", "moonshadow")
    leaves = [leaf_mask(rgb, k, night) if name in LEAFY else 1.0 for k in (False, True)]
    rim = 1.12 if name in LEAFY else 0.98
    out = np.zeros_like(xx)
    for x, y, a, b in own or TREES:
        front = (x, y) in IN_FRONT
        leaf = leaves[(x, y) in CHERRY and name != "mistfall"]
        if name in BARE and (x, y) not in BARE_KEEP:
            continue
        if own is None:
            x, y, a, b = x * sx + ox, y * sy + oy, a * sx, b * sy
        inside = np.clip((rim - np.hypot((xx - x) / a, (yy - y) / b)) / 0.3, 0, 1)
        height = np.clip((y + b - yy) / (2 * b), 0, 1)
        crown = inside * (0.2 + 0.8 * height) * min(1.0, 0.45 + b / 110) * leaf
        if name in BARE:
            crown = crown * 0.6
        if not front:
            crown = np.where(solid, 0, crown)
        out = np.maximum(out, crown)
    for l, t, r, b in FLAGS:
        l, r, t, b = l * sx + ox, r * sx + ox, t * sy + oy, b * sy + oy
        inside = (xx > l) & (xx < r) & (yy > t) & (yy < b + 3)
        out = np.maximum(out, inside * np.clip((yy - t) / (b - t), 0, 1) * 0.5)
    return soft(out, 1.2)


def light_map(name, rgb, xx, yy):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    lamps = (r > 0.93) & (g > 0.62) & (b < 0.55) & (r - b > 0.4)
    if name in ("deadcrown", "demonfall", "abyssgate", "moonshadow", "mistfall"):
        lamps = (r > 0.72) & (g > 0.4) & (r - b > 0.34) & ~((yy > 400) & (np.hypot(xx - 650, yy - 450) < 130))
    if name == "elderwood":
        lamps &= ~((xx > 770) & (xx < 1065) & (yy > 215) & (yy < 312))  # Bright sand, not light.
    out = soft(lamps, 1.2) * 0.4
    ore = np.zeros_like(lamps)

    def box(left, top, right, bottom):
        return (xx > left) & (yy > top) & (xx < right) & (yy < bottom)

    if name == "abyssgate":
        edge = (yy < 235) | (xx < 125) | (xx > 1140) | (yy > 560)
        tree = np.hypot((xx - 270) / 95, (yy - 205) / 78) < 1
        ore = (b > 0.5) & (b - g > 0.28) & (r > 0.25) & edge & ~tree & ~box(120, 530, 340, 620)
    elif name == "demonfall":
        lava = box(0, 0, 1280, 105) | box(760, 0, 1280, 180) | box(225, 130, 345, 245) | box(0, 635, 1280, 720)
        ore = (r > 0.45) & (r - g > 0.26) & (r - b > 0.32) & (lava | box(600, 415, 705, 455))
        ore &= ~solid_mask(SOLID, ((1, 1), (0, 0)))
    elif name == "deadcrown":
        lava = box(480, 420, 980, 568) | box(1000, 0, 1160, 100)
        ore = (r > 0.36) & (r - g > 0.16) & (r - b > 0.18) & lava
        # Not on townspeople or the flowers around the fountain.
        ore &= ~box(715, 460, 795, 545) & ~box(515, 500, 580, 580) & (np.hypot((xx - 652) / 100, (yy - 455) / 58) > 1)
    elif name == "moonshadow":
        luma = rgb.max(-1)
        ore = (luma - soft(luma, 5) > 0.12) & (box(0, 0, 510, 95) | box(690, 0, 1280, 95) | box(850, 128, 1150, 182))
        ore &= np.hypot(xx - 352, yy - 37) > 40
    return np.maximum(out, soft(ore, 1.2)), ore


def glints(ore, luma, count, name):
    score = np.where(ore, luma, 0)
    points = []
    gap = 13 if name == "moonshadow" else 17
    while len(points) < count:
        y, x = np.unravel_index(int(score.argmax()), score.shape)
        if score[y, x] <= 0:
            break
        points.append([int(x) * 2 + 1, int(y) * 2 + 1])
        cv2.circle(score, (int(x), int(y)), gap, 0, -1)
    return points


def main():
    yy, xx = np.mgrid[0 : SIZE[1], 0 : SIZE[0]].astype(np.float32)
    xx, yy = xx * 2 + 1, yy * 2 + 1
    data = {}
    LIFE.mkdir(parents=True, exist_ok=True)
    for f in sorted(VILLAGES.glob("*.webp")):
        name = f.stem
        rgb = np.asarray(Image.open(f).convert("RGB").resize(SIZE, Image.BOX), np.float32) / 255
        x, y, a, b = POOL.get(name, POOL[""])
        water = np.hypot((xx - x) / a, (yy - y) / b) < 1
        r, g, bl = rgb[..., 0], rgb[..., 1], rgb[..., 2]
        water &= (r - bl > 0.25) if name == "demonfall" else (bl - r > 0.12)
        light, ore = light_map(name, rgb, xx, yy)
        rgb8 = np.stack([sway_map(name, rgb, xx, yy), soft(water, 0.8), light], -1).clip(0, 1) * 255
        Image.fromarray(rgb8.astype(np.uint8)).save(LIFE / f"{name}.png", optimize=True)
        data[name] = glints(ore, rgb.max(-1), GLINTS.get(name, 0), name)
        print(name, "glints", len(data[name]), "water px", int(water.sum()))
    (ROOT / "data/world/town_life.json").write_text(json.dumps({"glints": data}, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    main()
