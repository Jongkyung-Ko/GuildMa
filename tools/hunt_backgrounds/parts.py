"""Cuts rocks, trees, pillars and other props out of the game's own paintings.

Every prop is a region of an existing background. The outline is found with GrabCut,
or by colour where the prop is plainly darker or brighter than what is behind it.
"""
from functools import lru_cache
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
BG = ROOT / "assets/backgrounds"

SRC = {
    "hunt": "combat_bg.png", "crypt": "dungeon_bg.png", "wolf": "missions/mission_wolf.png",
    "herb": "missions/mission_herb.png", "escort": "missions/mission_escort.png",
    "ruins": "missions/mission_ruins.png", "mine": "mine_interior.png",
    "abyss": "villages/abyssgate.png", "dead": "villages/deadcrown.png",
    "grave": "villages/gravehall.png", "meadow": "guildwar/meadow.jpg", "sky": "title_sky.png",
}

# name: (painting, how, outline points). Two points mean a box.
PARTS = {
    "rock_big": ("wolf", "cut", [(304, 308), (306, 250), (330, 208), (365, 205), (395, 240), (410, 306), (380, 312)]),
    "rock_group": ("wolf", "cut", [(724, 290), (732, 258), (760, 245), (775, 208), (805, 200), (835, 225), (865, 250), (874, 295), (820, 302)]),
    "rock_moss": ("wolf", "cut", [(150, 660), (152, 600), (185, 555), (245, 553), (285, 590), (302, 660)]),
    "rock_tall": ("wolf", "cut", [(180, 500), (200, 470), (240, 478), (275, 530), (270, 555), (205, 552)]),
    "rock_mid": ("wolf", "cut", [(853, 600), (865, 565), (900, 555), (935, 580), (948, 618), (860, 630)]),
    "rock_low": ("wolf", "cut", [(934, 700), (938, 650), (965, 617), (1010, 618), (1058, 655), (1052, 695)]),
    "rock_side": ("wolf", "cut", [(1090, 372), (1105, 300), (1140, 270), (1175, 285), (1195, 320), (1150, 385)]),
    "rock_wide": ("wolf", "cut", [(1162, 560), (1170, 500), (1205, 455), (1250, 460), (1275, 500), (1265, 560), (1200, 578)]),
    "stone_a": ("wolf", "cut", [(275, 350), (280, 322), (305, 316), (326, 345), (310, 352)]),
    "stone_b": ("wolf", "cut", [(260, 480), (264, 455), (285, 449), (300, 478)]),
    "stone_c": ("wolf", "cut", [(514, 634), (518, 606), (545, 602), (565, 625), (560, 637)]),
    "log_a": ("wolf", "cut", [(102, 375), (104, 338), (265, 298), (282, 322), (130, 380)]),
    "log_c": ("wolf", "cut", [(973, 530), (985, 488), (1010, 490), (1210, 590), (1205, 635), (1165, 642)]),
    "pine_a": ("hunt", "cut", [(72, 232), (74, 140), (110, 12), (135, 10), (180, 150), (176, 175), (140, 235), (105, 235)]),
    "pine_b": ("herb", "cut", [(70, 180), (90, 60), (125, -2), (170, 0), (222, 170), (220, 205), (180, 216), (178, 276), (112, 276), (126, 222), (72, 196)]),
    "pine_c": ("herb", "cut", [(758, 125), (805, 0), (820, 0), (856, 120), (825, 170), (798, 170)]),
    "pillar_a": ("ruins", "cut", [(222, 650), (222, 600), (234, 480), (250, 464), (290, 466), (300, 480), (302, 585), (326, 630), (322, 655)]),
    "pillar_b": ("ruins", "cut", [(950, 655), (965, 585), (978, 480), (995, 464), (1035, 468), (1042, 485), (1042, 580), (1058, 620), (1055, 660)]),
    "pillar_c": ("crypt", "cut", [(276, 690), (278, 560), (300, 553), (328, 570), (330, 640), (345, 668), (335, 692)]),
    "column": ("crypt", "cut", [(0, 575), (0, 275), (30, 275), (72, 310), (80, 520), (102, 560), (70, 578)]),
    "crate": ("escort", "cut", [(140, 530), (142, 448), (180, 436), (228, 445), (232, 500), (190, 536)]),
    "dead_tree": ("grave", "dark", [(396, 408), (520, 408), (524, 500), (472, 528), (466, 570), (430, 570), (422, 530), (390, 520), (392, 460)]),
    "tomb_a": ("grave", "cut", [(790, 550), (791, 495), (800, 490), (822, 496), (821, 550)]),
    "tomb_b": ("grave", "cut", [(746, 586), (747, 550), (760, 542), (780, 552), (781, 586)]),
    "tomb_c": ("grave", "cut", [(710, 598), (711, 566), (725, 559), (739, 568), (739, 598)]),
    "tomb_d": ("grave", "cut", [(945, 464), (946, 427), (958, 419), (971, 430), (971, 464)]),
    "banner_b": ("dead", "cut", [(598, 660), (598, 548), (638, 545), (640, 660)]),
    "crystal_a": ("abyss", "bright", [(1080, 0), (1215, 180)]),
    "crystal_b": ("abyss", "bright", [(10, 8), (110, 165)]),
    "crystal_c": ("abyss", "bright", [(1208, 100), (1280, 230)]),
    "crystal_d": ("abyss", "bright", [(930, 620), (990, 712)]),
    "crystal_e": ("abyss", "bright", [(75, 632), (135, 716)]),
    "crystal_f": ("abyss", "bright", [(1225, 612), (1280, 705)]),
    "gate_arch": ("crypt", "shape", [(532, 190), (532, 45), (560, 10), (600, 0), (690, 0), (724, 12), (748, 48), (748, 190)]),
    "rampart": ("dead", "cut", [(510, 690), (510, 590), (596, 580), (596, 690)]),
    "torch": ("ruins", "bright", [(108, 258), (142, 322)]),
}

FOOT_TRIM = {"rock_tall": 7, "pine_c": 6}


@lru_cache(None)
def painting(name):
    return cv2.imread(str(BG / SRC[name]))[:, :, :3]


@lru_cache(None)
def part(name):
    """BGRA cut-out, trimmed, with its foot on the last row."""
    src, how, pts = PARTS[name]
    img = painting(src)
    h, w = img.shape[:2]
    p = np.array(pts)
    x0, y0 = np.maximum(p.min(0) - 12, 0)
    x1, y1 = np.minimum(p.max(0) + 12, (w, h))
    crop = img[y0:y1, x0:x1].copy()
    inside = np.zeros(crop.shape[:2], np.uint8)
    if len(pts) == 2:
        (a, b), (c, d) = p - (x0, y0)
        inside[max(b, 0):d, max(a, 0):c] = 1
    else:
        cv2.fillPoly(inside, [(p - (x0, y0)).astype(np.int32)], 1)
    grey = cv2.cvtColor(crop, cv2.COLOR_BGR2GRAY).astype(np.float32)
    if how == "cut":
        mask = np.where(inside > 0, cv2.GC_PR_FGD, cv2.GC_BGD).astype(np.uint8)
        deep = cv2.distanceTransform(cv2.copyMakeBorder(inside, 1, 1, 1, 1, cv2.BORDER_CONSTANT), cv2.DIST_L2, 5)[1:-1, 1:-1]
        mask[deep > deep.max() * 0.4] = cv2.GC_FGD
        cv2.setRNGSeed(7)
        cv2.grabCut(crop, mask, None, np.zeros((1, 65)), np.zeros((1, 65)), 6, cv2.GC_INIT_WITH_MASK)
        alpha = ((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD)).astype(np.uint8)
        alpha = cv2.morphologyEx(alpha, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
        alpha = _main_pieces(alpha) * 255
    elif how == "shape":
        alpha = inside * 255
    elif how == "dark":
        around = cv2.GaussianBlur(grey, (0, 0), 18)
        alpha = np.clip((around * 0.90 - grey) * 9, 0, 255) * inside
        near = cv2.dilate((alpha > 50).astype(np.uint8), np.ones((3, 3), np.uint8))
        alpha = alpha * _main_pieces(near, 0.5)
    else:
        hsv = cv2.cvtColor(crop, cv2.COLOR_BGR2HSV)
        alpha = np.clip((hsv[:, :, 2].astype(np.float32) - 105) * 5, 0, 255) * inside
        solid = _main_pieces((alpha > 120).astype(np.uint8), 0.02)
        solid = cv2.morphologyEx(solid, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))
        solid = cv2.morphologyEx(solid, cv2.MORPH_CLOSE, np.ones((11, 11), np.uint8))
        edge, _ = cv2.findContours(solid, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
        alpha = cv2.drawContours(np.zeros_like(solid), edge, -1, 255, -1)
    out = np.dstack([crop, alpha.astype(np.uint8)])
    ys, xs = np.where(out[:, :, 3] > 60)
    if name in FOOT_TRIM:  # Flowers and grass left under the foot.
        out[ys.max() + 1 - FOOT_TRIM[name]:, :, 3] = 0
    if name == "pine_b":  # The painting cuts its top off, so it gets a pointed one.
        top, mid = ys.min(), 148 - x0
        for i in range(58):
            reach = 1 + (i // 2 * 2) * 0.5 + (i // 2 % 5) * 1.6
            out[top + i, :, 3] *= (np.abs(np.arange(out.shape[1]) - mid) <= reach).astype(np.uint8)
    ys, xs = np.where(out[:, :, 3] > 60)
    return out[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def _main_pieces(mask, share=0.08):
    n, lab, stats, _ = cv2.connectedComponentsWithStats(mask, connectivity=8)
    if n < 2:
        return mask
    big = stats[1:, cv2.CC_STAT_AREA].max()
    keep = [i for i in range(1, n) if stats[i, cv2.CC_STAT_AREA] >= big * share]
    return np.isin(lab, keep).astype(np.uint8)


if __name__ == "__main__":  # Contact sheet of every cut-out, for checking by eye.
    import sys
    sheet = np.full((1080, 1920, 3), (90, 140, 90), np.uint8)
    x = y = row = 0
    for key in PARTS:
        s = part(key)
        if x + s.shape[1] > 1910:
            x, y, row = 0, y + row + 18, 0
        hh, ww = min(s.shape[0], 1080 - y), s.shape[1]
        if hh <= 0:
            break
        a = s[:hh, :, 3:] / 255.0
        sheet[y:y + hh, x:x + ww] = (s[:hh, :, :3] * a + sheet[y:y + hh, x:x + ww] * (1 - a)).astype(np.uint8)
        cv2.putText(sheet, key, (x, y + hh + 10), 0, 0.35, (255, 255, 255), 1)
        x, row = x + max(ww, 60) + 8, max(row, hh)
    cv2.imwrite(sys.argv[1], sheet)
