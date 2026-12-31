"""Motion maps for the living world maps (shaders/world_map_life.gdshader).

python3 tools/world_map/build_life_maps.py [human|elf|orc ...]
Reads the 1280x720 painting of each world and writes to assets/effects/world_map/:
  <world>_flow.png  RG = direction and speed of the current, B = where it flows
  <world>_light.png R = lava, G = lake, B = waterfall
  <world>_air.png   R = snow or ash, G = fog, B = painted smoke (quarter size)
  <world>_puff.png  R = shade, G = opacity of one billow of smoke (human; shared by all worlds)
  <world>_glow.png  painted lights that breathe (elf, orc)
  <world>_mote.png  color of the fireflies, petals or embers in the air (elf, orc; quarter size)
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/effects/world_map"
W, H = 1280, 720

# All positions are on the 1280x720 plate.
# paths: (kind, speed, half width, points), always downstream.
# smoke: outlines of the painted smoke. puff: center and radius of one painted billow.
# floors: lowest y of the crater fire, of the smoke, and of the soft fire glow.
# lakes: outline, then the least green of its water. fog: center, radii, strength.
# snow_line: where the snowy (or ashen) north ends, as x and y lists. Flakes fall over its upper half.
# flakes: how clearly they show (default 1).
# motes: center, radii, color.
WORLDS = {
    "human": {
        "art": "world_map_background.jpg",
        "paths": [
            # River between the north and the center.
            ("fall", 1.0, 9, [(270, 186), (268, 222)]),
            ("water", .55, 10, [(256, 223), (280, 236), (302, 245), (311, 251)]),
            ("fall", 1.0, 8, [(311, 249), (311, 268)]),
            ("water", .55, 10, [(311, 267), (299, 276), (303, 285), (320, 294), (332, 300)]),
            ("fall", 1.0, 11, [(332, 299), (332, 316)]),
            ("water", .55, 11, [(330, 316), (333, 326), (342, 338), (356, 344), (370, 351)]),
            ("water", .55, 9, [(381, 367), (382, 380), (393, 392), (396, 402)]),
            ("fall", 1.0, 7, [(403, 361), (401, 386)]),
            ("water", .55, 9, [(410, 390), (396, 402), (374, 410), (352, 419), (330, 427), (328, 438)]),
            ("fall", 1.0, 13, [(331, 437), (331, 455)]),
            ("water", .35, 16, [(330, 455), (328, 470)]),
            # Below Eldria castle.
            ("fall", 1.0, 11, [(675, 368), (675, 388)]),
            ("fall", 1.0, 13, [(680, 388), (680, 409)]),
            ("water", .3, 14, [(682, 412), (690, 419), (712, 426)]),
            ("water", .3, 8, [(716, 403), (742, 409)]),
            # Lava of the south.
            ("lava", .5, 8, [(814, 441), (786, 441), (772, 446), (773, 465), (760, 471), (736, 479)]),
            ("lava", .5, 7, [(774, 477), (795, 484), (812, 481), (813, 491), (835, 494), (845, 505), (860, 508), (868, 518), (886, 522)]),
            ("lava", .5, 6, [(813, 491), (814, 511), (800, 516)]),
            ("lava", .5, 7, [(880, 540), (895, 548), (918, 555)]),
            ("lava", .55, 13, [(784, 562), (798, 573), (805, 588), (788, 601), (768, 607), (767, 617), (776, 628), (750, 634), (716, 638), (706, 646), (704, 657)]),
            ("lava", .5, 11, [(805, 590), (822, 592), (842, 600), (868, 604)]),
            ("lava", .4, 8, [(716, 592), (735, 598), (757, 602)]),
            ("lava", .8, 9, [(703, 656), (702, 684)]),
            ("lava", .5, 9, [(976, 639), (948, 648), (944, 653), (956, 661)]),
            ("lava", .8, 14, [(960, 659), (960, 683)]),
            ("lava", .3, 9, [(960, 684), (930, 691)]),
            ("lava", .3, 9, [(962, 684), (990, 688)]),
            ("lava", .35, 16, [(546, 512), (512, 532), (470, 566)]),
            # Volcano.
            ("lava", .5, 6, [(1148, 464), (1149, 488), (1146, 500), (1158, 517), (1148, 530), (1146, 538)]),
            ("lava", .5, 5, [(1127, 456), (1120, 480), (1113, 500)]),
            ("lava", .5, 6, [(1112, 458), (1095, 482), (1060, 495), (1020, 505)]),
            ("lava", .5, 6, [(1110, 494), (1100, 510), (1086, 521)]),
            ("lava", .5, 5, [(1162, 464), (1172, 496)]),
            ("lava", .35, 8, [(1146, 538), (1104, 541)]),
            ("lava", .35, 9, [(1148, 538), (1190, 540), (1242, 546)]),
            ("fire", .8, 26, [(1148, 462), (1150, 432)]),
            ("smoke", .8, 40, [(1152, 434), (1166, 410), (1200, 396), (1262, 374)]),
            ("smoke", .8, 24, [(1144, 434), (1124, 414), (1122, 398), (1136, 380), (1170, 366)]),
        ],
        "smoke": [[(1106, 412), (1122, 382), (1158, 370), (1190, 358), (1232, 352), (1268, 372), (1268, 424), (1222, 436), (1188, 430), (1176, 442), (1122, 438)]],
        "puff": (1228, 397, 30),
        "floors": (466, 440, 445),
        "lakes": [([(768, 318), (922, 318), (930, 345), (916, 372), (890, 396), (800, 390), (766, 350)], 95)],
        "fog": [(1010, 285, 80, 34, 1), (1085, 282, 90, 36, 1), (1160, 280, 75, 40, 1), (1070, 312, 90, 22, 1), (1095, 385, 60, 48, 1), (1120, 425, 45, 26, 1)],
        "snow_line": ([0, 60, 230, 420, 620, 800, 1000, 1120, 1280], [165, 190, 205, 235, 215, 190, 200, 225, 225]),
    },
    "elf": {
        "art": "elf_world_map.jpg",
        "paths": [
            # River between the north and the center.
            ("fall", 1.0, 11, [(266, 177), (266, 222)]),
            ("fall", 1.0, 6, [(289, 196), (289, 231)]),
            ("water", .55, 11, [(262, 222), (286, 233), (306, 243), (312, 248)]),
            ("fall", 1.0, 10, [(312, 247), (312, 269)]),
            ("water", .55, 11, [(311, 268), (302, 280), (314, 292), (330, 302)]),
            ("fall", 1.0, 11, [(334, 302), (334, 317)]),
            ("water", .55, 9, [(331, 317), (336, 330)]),
            ("fall", 1.0, 13, [(393, 360), (396, 388)]),
            ("water", .55, 10, [(398, 387), (400, 398), (388, 411), (370, 426), (354, 434)]),
            ("fall", 1.0, 11, [(351, 434), (351, 456)]),
            ("water", .35, 20, [(350, 456), (356, 474)]),
            # Below Lunasil castle.
            ("fall", 1.0, 12, [(682, 368), (682, 389)]),
            ("fall", 1.0, 13, [(688, 388), (688, 411)]),
            ("water", .3, 24, [(690, 412), (694, 434)]),
            # Into the moonlight lake.
            ("fall", 1.0, 5, [(850, 297), (850, 322)]),
            ("fall", 1.0, 4, [(868, 297), (868, 322)]),
            ("fall", 1.0, 4, [(877, 301), (877, 322)]),
        ],
        "smoke": [],
        "puff": None,
        "floors": (0, 0, 0),
        "lakes": [
            ([(784, 334), (830, 321), (900, 321), (938, 338), (932, 372), (900, 397), (840, 396), (794, 374)], 60),
            ([(348, 104), (392, 97), (446, 101), (440, 128), (400, 138), (352, 130)], 60),
            ([(762, 114), (790, 102), (842, 104), (858, 120), (846, 140), (806, 147), (764, 132)], 60),
        ],
        "fog": [(1112, 300, 34, 34, 1), (960, 262, 90, 20, .55), (880, 232, 60, 20, .55), (1090, 262, 70, 20, .5)],
        "snow_line": ([0, 100, 300, 420, 620, 800, 1000, 1200, 1280], [170, 175, 200, 225, 185, 195, 205, 190, 190]),
        "motes": [
            (178, 285, 125, 110, (90, 255, 225)), (640, 240, 110, 100, (90, 255, 225)), (480, 415, 100, 75, (90, 255, 225)),
            (1110, 268, 130, 50, (120, 255, 235)), (420, 290, 90, 45, (200, 255, 130)),
            (765, 268, 62, 46, (255, 150, 215)), (1050, 345, 95, 55, (255, 150, 215)),
            (190, 480, 110, 70, (255, 185, 80)), (790, 470, 110, 70, (255, 185, 80)), (1130, 480, 125, 70, (255, 185, 80)),
            (570, 490, 90, 60, (255, 170, 70)), (820, 580, 80, 40, (255, 185, 80)),
        ],
    },
    "orc": {
        "art": "orc_world_map.jpg",
        "paths": [
            # Ember gorge.
            ("lava", .5, 9, [(764, 436), (776, 452), (795, 470), (804, 482)]),
            ("lava", .55, 10, [(805, 480), (797, 498), (780, 512), (758, 522), (764, 532)]),
            ("lava", .55, 10, [(764, 531), (782, 542), (802, 552), (810, 564), (812, 582), (802, 595)]),
            ("lava", .55, 11, [(803, 594), (780, 608), (748, 622), (728, 632), (720, 648), (696, 660), (682, 668), (680, 684)]),
            ("lava", .3, 10, [(680, 682), (664, 688)]),
            ("lava", .3, 10, [(682, 682), (700, 690)]),
            ("lava", .4, 8, [(812, 482), (834, 495), (850, 510), (872, 525)]),
            ("lava", .3, 8, [(830, 552), (812, 562)]),
            # West of Mordum castle.
            ("lava", .45, 9, [(528, 488), (518, 506), (504, 524), (484, 538), (478, 552), (476, 570)]),
            ("lava", .45, 9, [(476, 570), (494, 576), (508, 586), (512, 598), (504, 610)]),
            ("lava", .3, 7, [(478, 550), (460, 556)]),
            ("lava", .3, 6, [(522, 566), (500, 574)]),
            ("lava", .3, 14, [(918, 656), (926, 668), (908, 680)]),
            # Volcano.
            ("lava", .5, 6, [(1118, 462), (1119, 492), (1130, 508), (1136, 524)]),
            ("lava", .5, 5, [(1102, 494), (1098, 520), (1084, 544)]),
            ("lava", .5, 5, [(1124, 528), (1130, 548), (1134, 560)]),
            ("lava", .5, 5, [(1100, 462), (1092, 476)]),
            ("lava", .45, 6, [(1072, 490), (1060, 508)]),
            ("lava", .45, 6, [(1184, 508), (1196, 530), (1212, 536)]),
            ("fire", .8, 25, [(1117, 458), (1118, 428)]),
            # Painted smoke: the volcano, then the columns of the north from west to east.
            ("smoke", .8, 40, [(1118, 428), (1130, 408), (1165, 390), (1200, 356)]),
            ("smoke", .8, 24, [(1108, 428), (1094, 416), (1112, 400), (1140, 392)]),
            ("smoke", .8, 32, [(248, 102), (264, 76), (284, 48), (312, 10)]),
            ("smoke", .6, 30, [(226, 90), (232, 50), (244, 4)]),
            ("smoke", .7, 18, [(450, 56), (456, 38), (466, 20)]),
            ("smoke", .7, 26, [(727, 82), (740, 50), (768, 8)]),
            ("smoke", .7, 16, [(880, 68), (884, 40), (892, 14)]),
            ("smoke", .7, 26, [(1024, 108), (1036, 76), (1044, 50)]),
            ("smoke", .8, 30, [(1056, 148), (1080, 112), (1110, 74)]),
            ("smoke", .6, 44, [(1050, 122), (1076, 76), (1110, 30), (1130, 0)]),
        ],
        "smoke": [
            [(1088, 418), (1098, 402), (1122, 388), (1142, 376), (1140, 350), (1172, 342), (1210, 348), (1208, 376), (1190, 402), (1170, 416), (1140, 420), (1130, 430), (1100, 430)],
            [(242, 104), (246, 78), (256, 56), (262, 36), (290, 10), (322, 6), (324, 34), (308, 62), (290, 84), (262, 104)],
            [(212, 76), (220, 40), (222, 2), (290, 2), (262, 36), (248, 72), (240, 94), (222, 96)],
            [(446, 56), (444, 36), (452, 20), (480, 16), (476, 34), (464, 50), (456, 58)],
            [(720, 84), (722, 58), (732, 36), (752, 8), (792, 2), (786, 24), (760, 44), (748, 66), (734, 82)],
            [(872, 68), (868, 46), (876, 16), (904, 10), (900, 32), (890, 54), (886, 70)],
            [(1008, 110), (1016, 80), (1022, 54), (1044, 46), (1050, 72), (1040, 98), (1026, 112)],
            [(1044, 150), (1050, 128), (1074, 106), (1080, 84), (1100, 70), (1124, 74), (1120, 98), (1100, 116), (1090, 136), (1072, 150)],
            [(1030, 120), (1050, 84), (1066, 40), (1072, 2), (1176, 2), (1164, 34), (1130, 68), (1090, 72), (1066, 108), (1046, 128)],
        ],
        "puff": None,
        "floors": (464, 432, 440),
        "lakes": [],
        "fog": [
            (90, 60, 130, 55, .75), (380, 30, 130, 34, .7), (620, 14, 160, 20, .6), (960, 50, 120, 38, .75), (1220, 60, 100, 55, .75),
            (225, 210, 80, 34, .8), (420, 118, 70, 18, .5), (1104, 188, 36, 24, .7), (1000, 478, 62, 18, .8), (880, 122, 60, 16, .4),
        ],
        "snow_line": ([0, 1280], [250, 250]),
        "flakes": 0.85,
        "motes": [
            (790, 520, 90, 100, (255, 130, 40)), (490, 550, 70, 70, (255, 130, 40)), (690, 650, 70, 45, (255, 130, 40)),
            (785, 245, 60, 45, (255, 125, 40)), (780, 335, 45, 30, (255, 125, 40)), (1130, 520, 95, 50, (255, 130, 40)),
            (920, 655, 45, 35, (255, 130, 40)), (165, 150, 32, 32, (255, 125, 40)), (180, 392, 110, 28, (255, 125, 40)),
            (235, 80, 32, 34, (255, 125, 40)), (640, 440, 90, 70, (255, 115, 35)), (590, 670, 32, 24, (255, 130, 40)),
        ],
    },
}


def soft(mask, blur):
    return np.asarray(Image.fromarray((mask * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(blur))) / 255.0


def poly(points):
    img = Image.new("L", (W, H))
    ImageDraw.Draw(img).polygon(points, fill=255)
    return np.asarray(img) > 0


def save(rgb, world, name, small=False):
    img = Image.fromarray((rgb.clip(0, 1) * 255).round().astype("uint8"))
    if small:
        img = img.resize((W // 4, H // 4), Image.LANCZOS)
    img.save(OUT / f"{world}_{name}.png")


def ellipse(xx, yy, cx, cy, rx, ry):
    return np.clip(1.35 - np.hypot((xx - cx) / rx, (yy - cy) / ry), 0, 1)


def build(world):
    spec = WORLDS[world]
    fire_floor, smoke_floor, glow_split = spec["floors"]
    art = np.asarray(Image.open(ROOT / "assets/backgrounds" / spec["art"]).convert("RGB")).astype(float)
    assert art.shape[:2] == (H, W)
    r, g, b = art[..., 0], art[..., 1], art[..., 2]
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    blue = ((b > r + 28) & (b > 95) & (b >= g - 12)) | (art.min(-1) > 165)
    hot = (r > 165) & (r - b > 85) & (r - g > 25) | (r > 215) & (g > 150) & (b < 130)
    vein = hot
    if world == "orc":
        # The orc lava is painted as thin veins on dark rock.
        hot |= (r > 140) & (r - b > 75) & (r - g > 55)
        vein = hot | (r > 112) & (r - b > 62) & (r - g > 42)
    smoke = np.zeros((H, W), bool)
    for outline in spec["smoke"]:
        smoke |= poly(outline)

    best = np.full((H, W), 1e9)
    flow = np.zeros((H, W, 2))
    area = {k: np.zeros((H, W), bool) for k in ("fall", "water", "lava", "fire", "smoke")}
    for kind, speed, half, pts in spec["paths"]:
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            dx, dy = bx - ax, by - ay
            n = np.hypot(dx, dy)
            t = np.clip(((xx - ax) * dx + (yy - ay) * dy) / n ** 2, 0, 1)
            d = np.hypot(xx - ax - t * dx, yy - ay - t * dy)
            near = d / half
            take = near < best
            best[take] = near[take]
            flow[take] = np.array([dx, dy]) / n * speed
            area[kind] |= near <= 1
    lava = area["lava"] & vein
    fall = area["fall"] & blue
    water = (area["water"] & blue) | fall
    fire = area["fire"] & hot & (yy < fire_floor)
    moving = water | lava | fire
    strength = np.maximum(soft(moving, 0.9), soft(smoke & (yy < smoke_floor), 5) * (yy < smoke_floor))
    # Round the bends without mixing neighbours that run apart.
    turn = [soft(flow[..., i] * 0.5 + 0.5, 2.0) for i in range(2)]
    save(np.dstack([*turn, strength]), world, "flow")

    glow = lava | fire
    lake = np.zeros((H, W), bool)
    for outline, green in spec["lakes"]:
        lake |= poly(outline) & (b > r + 45) & (g > green) & (b >= g - 8)
    lake &= ~fall
    save(np.dstack([np.where(yy < glow_split, soft(glow, 4.0), soft(glow, 1.0)), soft(lake, 0.8), soft(fall, 0.8)]), world, "light")

    if spec["puff"]:
        cx, cy, rad = spec["puff"]
        cut = Image.fromarray(art.astype("uint8")).crop((cx - rad, cy - rad, cx + rad, cy + rad)).resize((128, 128), Image.LANCZOS)
        gray = np.asarray(cut.convert("L")).astype(float)
        gray = (gray - gray.min()) / (gray.max() - gray.min())
        py, px = np.mgrid[-1:1:128j, -1:1:128j]
        turn = np.arctan2(py, px)
        # A lumpy outline like the painted billows.
        rim = 0.84 + 0.06 * np.sin(turn * 5 + 0.7) + 0.05 * np.sin(turn * 8 + 2.1)
        alpha = np.clip((rim - np.hypot(px, py)) / 0.2, 0, 1)
        save(np.dstack([gray, alpha, np.zeros_like(gray)]), world, "puff")

    line = np.interp(xx, *spec["snow_line"])
    snow = np.clip((line * 0.5 + 20 - yy) / 40, 0, 1) * spec.get("flakes", 1)
    fog = np.zeros((H, W))
    for cx, cy, rx, ry, much in spec["fog"]:
        fog = np.maximum(fog, ellipse(xx, yy, cx, cy, rx, ry) * much)
    save(np.dstack([snow, soft(fog, 10), soft(smoke, 4)]), world, "air", True)

    if "motes" not in spec:
        return
    # Painted lights: crystals and runes of the elves, lanterns and embers in the south.
    near = np.zeros((H, W))
    lead = np.zeros((H, W))
    mote = np.zeros((H, W, 3))
    for cx, cy, rx, ry, color in spec["motes"]:
        spot = ellipse(xx, yy, cx, cy, rx, ry)
        near = np.maximum(near, spot)
        first = spot > lead
        lead[first] = spot[first]
        mote[first] = np.array(color) / 255.0
    teal = (g > 165) & (b > 150) & (r < 150) & (g > r + 60)
    amber = (r > 205) & (g > 110) & (b < 130) & (r - b > 95) if world == "elf" else hot
    lamp = (teal | amber) & (near > 0.05) & ~moving & ~lake
    glow = np.maximum(soft(lamp, 0.8), np.clip(soft(lamp, 5) * 1.6, 0, 0.7)) * np.clip(near * 3, 0, 1)
    save(np.repeat(glow[..., None], 3, 2), world, "glow")
    # Nothing floats over the sea.
    sea = soft(soft((b > r + 45) & (b > g + 12), 3) > 0.75, 5)
    save(mote * (lead * np.clip(1 - sea * 1.6, 0, 1))[..., None], world, "mote", True)


for name in sys.argv[1:] or WORLDS:
    build(name)
