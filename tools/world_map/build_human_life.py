"""Motion maps for the living human world map (shaders/world_map_life.gdshader).

python3 tools/world_map/build_human_life.py
Reads assets/backgrounds/world_map_background.jpg (1280x720) and writes to assets/effects/world_map/:
  human_flow.png  RG = direction and speed of the current, B = where it flows
  human_light.png R = lava, G = lake, B = waterfall
  human_air.png   R = snowfall, G = fog, B = painted volcano smoke (quarter size)
  human_puff.png  R = shade, G = opacity of one billow of smoke
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/effects/world_map"
W, H = 1280, 720

# (kind, speed, half width, points) on the 1280x720 plate, always downstream.
PATHS = [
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
]
SMOKE = [(1106, 412), (1122, 382), (1158, 370), (1190, 358), (1232, 352), (1268, 372), (1268, 424), (1222, 436), (1188, 430), (1176, 442), (1122, 438)]
# One billow of the painted plume: center and radius. Fresh smoke is made of copies of it.
PUFF = (1228, 397, 30)
LAKE = [(768, 318), (922, 318), (930, 345), (916, 372), (890, 396), (800, 390), (766, 350)]
FOG = [(1010, 285, 80, 34), (1085, 282, 90, 36), (1160, 280, 75, 40), (1070, 312, 90, 22), (1095, 385, 60, 48), (1120, 425, 45, 26)]


def soft(mask, blur):
    return np.asarray(Image.fromarray((mask * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(blur))) / 255.0


def poly(points):
    img = Image.new("L", (W, H))
    ImageDraw.Draw(img).polygon(points, fill=255)
    return np.asarray(img) > 0


def main():
    art = np.asarray(Image.open(ROOT / "assets/backgrounds/world_map_background.jpg").convert("RGB")).astype(float)
    assert art.shape[:2] == (H, W)
    r, g, b = art[..., 0], art[..., 1], art[..., 2]
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    blue = ((b > r + 28) & (b > 95) & (b >= g - 12)) | (art.min(-1) > 165)
    hot = (r > 165) & (r - b > 85) & (r - g > 25) | (r > 215) & (g > 150) & (b < 130)
    smoke = poly(SMOKE)

    best = np.full((H, W), 1e9)
    flow = np.zeros((H, W, 2))
    area = {k: np.zeros((H, W), bool) for k in ("fall", "water", "lava", "fire", "smoke")}
    for kind, speed, half, pts in PATHS:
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
    lava = area["lava"] & hot
    fall = area["fall"] & blue
    water = (area["water"] & blue) | fall
    fire = area["fire"] & hot & (yy < 466)
    moving = water | lava | fire
    strength = np.maximum(soft(moving, 0.9), soft(smoke & (yy < 440), 5) * (yy < 440))
    # Round the bends without mixing neighbours that run apart.
    turn = [soft(flow[..., i] * 0.5 + 0.5, 2.0) for i in range(2)]
    Image.fromarray((np.dstack([*turn, strength]) * 255).round().astype("uint8")).save(OUT / "human_flow.png")

    glow = lava | fire
    lake = poly(LAKE) & (b > r + 45) & (g > 95) & (b >= g - 8)
    Image.fromarray((np.dstack([np.where(yy < 445, soft(glow, 4.0), soft(glow, 1.0)), soft(lake, 0.8), soft(fall, 0.8)]) * 255).round().astype("uint8")).save(OUT / "human_light.png")

    cx, cy, rad = PUFF
    cut = Image.fromarray(art.astype("uint8")).crop((cx - rad, cy - rad, cx + rad, cy + rad)).resize((128, 128), Image.LANCZOS)
    gray = np.asarray(cut.convert("L")).astype(float)
    gray = (gray - gray.min()) / (gray.max() - gray.min())
    py, px = np.mgrid[-1:1:128j, -1:1:128j]
    turn = np.arctan2(py, px)
    # A lumpy outline like the painted billows.
    rim = 0.84 + 0.06 * np.sin(turn * 5 + 0.7) + 0.05 * np.sin(turn * 8 + 2.1)
    alpha = np.clip((rim - np.hypot(px, py)) / 0.2, 0, 1)
    Image.fromarray((np.dstack([gray, alpha, np.zeros_like(gray)]) * 255).round().astype("uint8")).save(OUT / "human_puff.png")

    # The snow line runs from the western cliff to the ice floes.
    line = np.interp(xx, [0, 60, 230, 420, 620, 800, 1000, 1120, 1280], [165, 190, 205, 235, 215, 190, 200, 225, 225])
    # Snow falls over the upper half of the north, the mountains, and thins out below them.
    snow = np.clip((line * 0.5 + 20 - yy) / 40, 0, 1)
    fog = np.zeros((H, W))
    for cx, cy, rx, ry in FOG:
        fog = np.maximum(fog, np.clip(1.35 - np.hypot((xx - cx) / rx, (yy - cy) / ry), 0, 1))
    fog = soft(fog, 10)
    plume = soft(smoke, 4)
    air = Image.fromarray((np.dstack([snow, fog, plume]) * 255).round().astype("uint8"))
    air.resize((W // 4, H // 4), Image.LANCZOS).save(OUT / "human_air.png")


main()
