#!/usr/bin/env python3
"""Replace Korean text painted into UI images with English.

    python3 tools/build_i18n_art.py            # previews + comparison sheets in tools/i18n_preview/
    python3 tools/build_i18n_art.py --apply    # overwrite assets/ (only after the owner approves)

The Korean pictures are read from git (KOREAN), so running it again never draws over English text.

Needs Pillow, numpy and opencv-python. Sizes and paths never change.
"""
import argparse
import io
import subprocess
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "tools/i18n_preview"
KOREAN = "b3938a8b03c51a11232fb035dd42d6f802f695ac"  # last commit with the Korean pictures
BOLD = str(ROOT / "assets/fonts/NotoSansKR-Bold.otf")
REGULAR = str(ROOT / "assets/fonts/NotoSansKR-Regular.otf")
WHITE = (250, 250, 250)
CREAM = (250, 238, 196)
SS = 4  # text is drawn at 4x and scaled down


def text(s, erase, at, size, color=WHITE, **kw):
    """erase: box holding the Korean text. at: box the English text must fit. size: largest font size."""
    return dict(s=s, erase=erase, at=at, size=size, color=color, **kw)


def bar(s, on, left):
    if on:
        return [text(s, (left + 6, 34, 434, 112), (left + 14, 34, 432, 106), 48, shadow=True)]
    return [text(s, (left, 26, 428, 104), (left, 26, 424, 98), 50, erase_mode="clear", shadow=True)]


def tile(s, box, fit):
    return [text(s, box, fit, 17, (242, 242, 242), erase_mode="flat", crisp=True)]


def item_names():
    """The 24 item cells. The painted Korean had no meaning, so each cell is named after its icon."""
    rows = ["Potion Potion Potion Potion Drum Drum Drum Drum",
            "Herb Elixir Elixir Scroll Herb Scroll Scroll Scroll",
            "Tonic Scroll Tonic Barrel Barrel Barrel Barrel Barrel"]
    centers = [86, 187, 288, 388, 487, 585, 682, 780]
    out = []
    for row, y, count in zip(rows, (890, 993, 1094), (4, 6, 4)):
        for name, x in zip(row.split(), centers):
            ## The "x3" on the right hangs into the first rows of the name, so that corner is kept.
            out.append(text(name, (x - 32, y, x + 18, y + 22), (x - 38, y, x + 38, y + 24), 17, side="left", shadow=True))
            out.append(text("", (x + 18, y + count, x + 34, y + 22), None, 0, side="right"))
    return out


def member_cards():
    """18 member cards: the name, and the unreadable marks between the two bars."""
    out = []
    for x, mark, name in ((101, 116, "Iron"), (268, 279, "Kai"), (431, 442, "Kay")):
        for y in (541, 639, 740, 839, 940, 1041):
            out.append(text(name, (x, y, x + 60, y + 24), (x + 1, y, x + 68, y + 24), 19, align="left", shadow=True))
            out.append(text("", (mark, y + 57, mark + 42, y + (65 if y == 541 else 66)), None, 0, erase_mode="row"))
    return out


def gate_card(y, gate, allies, foes, state, color):
    """One gate of the 'battle status' list."""
    return [
        text(gate, (99, y, 136, y + 25), (100, y, 200, y + 24), 18, align="left", shadow=True),
        text(f"Allies {allies}/50", (184, y + 28, 260, y + 46), (185, y + 28, 262, y + 46), 14, align="left", shadow=True),
        text("Foes", (101, y + 45, 131, y + 61), (102, y + 45, 170, y + 61), 13, align="left", shadow=True),
        text(f"Foes {foes}/50", (184, y + 58, 260, y + 77), (185, y + 58, 262, y + 77), 14, align="left", shadow=True),
        text(state, (171, y + 90, 223, y + 112), (170, y + 90, 226, y + 112), 15, color, shadow=True),
    ]


RED, BLUE, GOLD = (250, 196, 184), (178, 232, 248), (252, 232, 70)
GUILD = "assets/ui/guild/menu/"
HALL = "assets/ui/party/guild_members/"
SPECS = {
    "1_visible": {
        HALL + "icons/title_bar.png": [
            text("Guild Hall", (57, 13, 118, 42), (54, 13, 120, 41), 17, CREAM, shadow=True)],
        "assets/ui/siege/left_battle_live.png": [
            text("Battle Status", (335, 18, 532, 74), (320, 18, 544, 72), 42, (243, 214, 150), shadow=True),
            text("Allies", (384, 110, 474, 160), (350, 112, 510, 160), 38, shadow=True),
            text("Enemies", (384, 360, 474, 411), (340, 361, 520, 410), 38, shadow=True),
            text("West Attack", (128, 605, 246, 643), (122, 606, 276, 643), 25, (236, 208, 150), shadow=True),
            text("South Attack", (398, 605, 518, 643), (390, 606, 550, 643), 25, (236, 208, 150), shadow=True),
            text("East Attack", (672, 605, 794, 643), (664, 606, 820, 643), 25, (236, 208, 150), shadow=True),
            text("Lord Buffs", (372, 772, 492, 808), (366, 772, 498, 808), 26, (243, 214, 150), shadow=True),
            *item_names(),
        ],
        "assets/backgrounds/siege/siege_ui_layout_ref.png": [
            text("Siege", (97, 9, 181, 45), (98, 8, 196, 45), 33, (252, 222, 74), align="left", shadow=True),
            text("Attack", (346, 20, 408, 47), (348, 20, 409, 47), 22, (190, 232, 244), shadow=True),
            text("Defend", (566, 20, 627, 47), (567, 20, 628, 47), 22, (246, 206, 186), shadow=True),
            text("Reserves", (89, 878, 188, 911), (90, 878, 194, 911), 24, align="left", shadow=True),
            text("Deploy zone:", (338, 879, 467, 911), (341, 879, 466, 911), 19, shadow=True),
            text("West", (493, 879, 542, 911), (488, 879, 546, 911), 21, (150, 226, 240), shadow=True),
            text("Tank", (664, 879, 707, 910), (664, 879, 708, 910), 19, shadow=True),
            text("Healer", (948, 879, 991, 910), (945, 879, 993, 910), 17, shadow=True),
            text("Mage", (1079, 879, 1137, 910), (1080, 879, 1138, 910), 19, shadow=True),
            text("Deploy", (1489, 876, 1600, 914), (1486, 876, 1602, 914), 32, (38, 28, 10)),
            text("Plaza Control", (967, 9, 1097, 34), (968, 9, 1100, 34), 19, align="left", shadow=True),
            text("Battle Status", (55, 100, 130, 125), (56, 100, 180, 125), 19, align="left", shadow=True),
            *gate_card(148, "West Gate", 12, 15, "Clash", RED),
            *gate_card(282, "South Gate", 18, 20, "Defend", BLUE),
            *gate_card(415, "East Gate", 14, 12, "Fight", GOLD),
            text("Lord Buffs", (55, 562, 130, 586), (56, 562, 180, 586), 19, align="left", shadow=True),
            text("ATK", (156, 612, 206, 635), (157, 612, 206, 635), 18, shadow=True),
            text("DEF", (156, 647, 206, 670), (157, 647, 206, 670), 18, shadow=True),
            text("Range: 300", (120, 681, 210, 700), (122, 681, 210, 700), 14, align="left", shadow=True),
            text("Battle Items", (45, 722, 133, 745), (46, 722, 180, 745), 19, align="left", shadow=True),
            text("West Gate", (577, 335, 628, 365), (560, 335, 646, 365), 20, shadow=True),
            text("Drag to move the map", (760, 769, 969, 794), (761, 769, 984, 794), 19, align="left", shadow=True),
            text("Wheel to zoom", (760, 795, 888, 820), (761, 795, 984, 820), 19, align="left", shadow=True),
            text("Minimap", (1407, 86, 1460, 109), (1408, 86, 1500, 109), 19, align="left", shadow=True),
            text("View All", (1568, 86, 1639, 109), (1564, 86, 1643, 109), 18, shadow=True),
            text("West", (1384, 191, 1420, 213), (1380, 191, 1424, 213), 17, shadow=True),
            text("East", (1609, 191, 1645, 213), (1606, 191, 1648, 213), 17, shadow=True),
            text("South", (1500, 275, 1536, 297), (1494, 275, 1542, 297), 17, shadow=True),
            text("Zone Orders", (1414, 328, 1489, 352), (1415, 328, 1580, 352), 19, align="left", shadow=True),
            *[t for y, gate, state, color in ((374, "West Gate", "Clash", RED), (416, "South Gate", "Defend", BLUE),
                                              (458, "East Gate", "Fight", GOLD))
              for t in (text(gate, (1384, y, 1421, y + 23), (1385, y, 1474, y + 23), 17, align="left", shadow=True),
                        text(state, (1490, y, 1545, y + 23), (1482, y, 1553, y + 23), 17, color, shadow=True),
                        text("Order", (1586, y, 1620, y + 23), (1579, y, 1623, y + 23), 15, shadow=True))],
            text("Members (37/50)", (1407, 513, 1592, 541), (1409, 513, 1600, 541), 20, align="left", shadow=True),
            *[t for y, name, state, color in (
                (556, "Marc (Lv.35)", "Fighting", WHITE), (602, "Reina (Lv.34)", "Fighting", WHITE),
                (647, "Kyle (Lv.34)", "Fighting", WHITE), (693, "Seria (Lv.33)", "Standby", GOLD),
                (739, "Aylin (Lv.33)", "Fighting", WHITE), (785, "Ronan (Lv.32)", "Fighting", WHITE))
              for t in (text(name, (1443, y - 1, 1537, y + 18), (1444, y - 1, 1580, y + 18), 15, align="left", shadow=True),
                        text(state, (1596, y + 5, 1642, y + 26), (1591, y + 5, 1647, y + 26), 14, color, shadow=True))],
        ],
        "assets/ui/siege/right_battle_ref.png": [
            text("Gate HP", (26, 275, 110, 304), (27, 275, 180, 304), 24, align="left", shadow=True),
            *[text(s, (39, y, 80, y + 24), (40, y, 98, y + 24), 20, align="left", shadow=True)
              for s, y in (("West", 317), ("South", 351), ("East", 384))],
            text("Attack", (94, 441, 135, 467), (90, 441, 162, 467), 21, shadow=True),
            text("Defend", (249, 441, 290, 467), (244, 441, 316, 467), 21, shadow=True),
            text("Support", (413, 441, 454, 467), (404, 441, 484, 467), 21, shadow=True),
            text("Member Status", (25, 497, 141, 524), (27, 497, 260, 524), 24, align="left", shadow=True),
            *member_cards(),
        ],
    },
    "2_loaded_but_covered": {
        **{f"{GUILD}bars/bar_{n}_{st}.png": bar(s, st == "on", left)
           for n, s, left in [("members", "Members", 190), ("party", "Party Setup", 190),
                              ("roster", "Members", 192), ("town", "To Town", 200)]
           for st in ("off", "on")},
        **{f"{GUILD}menu_{n}_{st}.png": tile(s, box, fit)
           for n, s, box, fit in [
               ("member", "Members", (48, 88, 102, 110), (34, 87, 114, 110)),
               ("party", "Party Setup", (34, 86, 107, 108), (24, 86, 128, 108)),
               ("ability", "Stats", (38, 88, 90, 110), (36, 87, 94, 110)),
               ("facility", "Facilities", (39, 91, 74, 113), (25, 90, 99, 113))]
           for st in ("off", "on")},
        **{f"{GUILD}glyphs/glyph_{n}_{st}.png": [text("", (0, top, 64, 64), None, 0, erase_mode="flat")]
           for n, top in [("member", 53), ("party", 52), ("ability", 52), ("facility", 53)]
           for st in ("off", "on")},
        HALL + "headers/header_hunt.png": [
            text("Hunt Party", (34, 7, 88, 29), (33, 7, 91, 29), 14, (250, 226, 130), slant=0.18, shadow=True)],
        HALL + "headers/header_train.png": [
            text("Train Party", (38, 7, 89, 29), (36, 7, 94, 29), 14, (250, 226, 130), slant=0.18, shadow=True)],
        HALL + "headers/header_defend.png": [
            text("Guard Party", (35, 7, 87, 29), (33, 7, 92, 29), 14, (250, 226, 130), slant=0.18, shadow=True)],
    },
}


def erase(img: np.ndarray, spec: dict) -> None:
    x0, y0, x1, y1 = spec["erase"]
    mode = spec.get("erase_mode", "paint")
    if mode == "clear":
        img[y0:y1, x0:x1] = 0
        return
    if mode == "flat":
        colors, n = np.unique(img[..., :3].reshape(-1, 3), axis=0, return_counts=True)
        img[y0:y1, x0:x1, :3] = colors[n.argmax()]
        return
    if mode == "row":
        ## Marks lying on level bars: every row takes the clean colour just left of them.
        img[y0:y1, x0:x1, :3] = img[y0:y1, max(0, x0 - 3):x0, :3].astype(float).mean(axis=1).round()[:, None]
        return
    ## Each row blends from the clean pixel left of the text to the one right of it.
    left = img[y0:y1, max(0, x0 - 3):x0, :3].astype(float).mean(axis=1)
    right = img[y0:y1, x1:x1 + 3, :3].astype(float).mean(axis=1)
    if spec.get("side"):  # only one side is clean
        left = right = left if spec["side"] == "left" else right
    t = np.linspace(0, 1, x1 - x0)[None, :, None]
    fill = left[:, None] * (1 - t) + right[:, None] * t
    box = img[y0:y1, x0:x1, :3].astype(float)
    ink = (np.abs(box - fill).max(axis=2) > 22).astype(np.uint8)
    ink = cv2.dilate(ink, np.ones((3, 3), np.uint8), iterations=2)
    soft = cv2.GaussianBlur(ink.astype(np.float32), (0, 0), 1.0)
    soft = np.maximum(soft, ink)[..., None]
    img[y0:y1, x0:x1, :3] = (box * (1 - soft) + fill * soft).round().astype(np.uint8)


def draw(img: Image.Image, spec: dict) -> Image.Image:
    if not spec["s"]:
        return img
    x0, y0, x1, y1 = spec["at"]
    w, h = x1 - x0, y1 - y0
    k = 1 if spec.get("crisp") else SS
    size = spec["size"]
    slant = spec.get("slant", 0.0)
    while True:
        font = ImageFont.truetype(BOLD, size * k)
        l, t, r, b = font.getbbox(spec["s"])
        if (r - l) + slant * (b - t) <= (w - 2) * k or size <= 7:
            break
        size -= 1
    ## One baseline per font size, whatever letters the word has.
    cap = font.getbbox("H")
    layer = Image.new("L", (w * k, h * k))
    d = ImageDraw.Draw(layer)
    if spec.get("crisp"):
        d.fontmode = "1"
    x = k if spec.get("align") == "left" else ((w * k) - (r - l)) // 2
    d.text((x - l, (h * k - (cap[3] - cap[1])) // 2 - cap[1]), spec["s"], font=font, fill=255)
    if slant:
        layer = layer.transform(layer.size, Image.AFFINE, (1, slant, -slant * h * k / 2, 0, 1, 0), Image.BICUBIC)
    if k > 1:
        layer = layer.resize((w, h), Image.LANCZOS)
    full = Image.new("L", img.size)
    full.paste(layer, (x0, y0))
    out = img
    if spec.get("shadow"):
        a = cv2.dilate(np.array(full), np.ones((3, 3), np.uint8))
        a = cv2.GaussianBlur(a, (0, 0), 0.9)
        a = np.roll(a, 1, axis=0)
        shade = Image.new("RGBA", img.size, (0, 0, 0, 0))
        shade.putalpha(Image.fromarray((a * 0.75).astype(np.uint8)))
        out = Image.alpha_composite(out, shade)
    ink = Image.new("RGBA", img.size, tuple(spec["color"]) + (0,))
    ink.putalpha(full)
    return Image.alpha_composite(out, ink)


def korean(path: str) -> Image.Image:
    data = subprocess.run(["git", "show", f"{KOREAN}:{path}"], cwd=ROOT, check=True, capture_output=True).stdout
    return Image.open(io.BytesIO(data))


def build(path: str, specs: list) -> Image.Image:
    src = korean(path)
    a = np.array(src.convert("RGBA"))
    for s in specs:
        erase(a, s)
    out = Image.fromarray(a)
    for s in specs:
        out = draw(out, s)
    return out.convert(src.mode)


def on_checker(im: Image.Image) -> Image.Image:
    bg = Image.new("RGBA", im.size, (52, 56, 74, 255))
    return Image.alpha_composite(bg, im.convert("RGBA")).convert("RGB")


def sheet(name: str, pairs: list) -> None:
    """Original | English side by side. Long strips go one above the other so they stay readable."""
    f = ImageFont.truetype(REGULAR, 17)
    cw, pad = 620, 14
    cells = []
    for path, before, after in pairs:
        wide = before.width / before.height > 8
        w = 2 * cw + pad if wide else cw
        ims = []
        for im in (before, after):
            im = on_checker(im)
            k = min(w / im.width, (200 if len(pairs) > 14 else 1150) / im.height, 4.0)
            ims.append(im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS))
        cells.append((path, wide, ims))
    cols = 1 if len(cells) < 15 else 2
    per = -(-len(cells) // cols)  # rows in a column
    high = [max((2 * c[2][0].height + pad if c[1] else c[2][0].height) for c in cells[r::per]) + 44 for r in range(per)]
    col_w = 2 * cw + 3 * pad
    S = Image.new("RGB", (cols * col_w, sum(high) + 44), (30, 32, 42))
    d = ImageDraw.Draw(S)
    for c in range(cols):
        d.text((c * col_w + pad, 10), "원본 (긴 띠는 위)", font=f, fill=(255, 220, 120))
        d.text((c * col_w + cw + 2 * pad, 10), "영어 (긴 띠는 아래)", font=f, fill=(255, 220, 120))
    for i, (path, wide, ims) in enumerate(cells):
        c, r = divmod(i, per)
        x, y = c * col_w + pad, 44 + sum(high[:r])
        d.text((x, y), path.replace("assets/", "", 1), font=f, fill=(200, 205, 220))
        S.paste(ims[0], (x, y + 26))
        S.paste(ims[1], (x, y + 26 + ims[0].height + 6) if wide else (x + cw + pad, y + 26))
    S.save(OUT / name, quality=92, subsampling=0)
    print("sheet", name, S.size)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true", help="overwrite the original images")
    args = ap.parse_args()
    for group, files in SPECS.items():
        pairs = []
        for path, specs in files.items():
            after = build(path, specs)
            if args.apply:
                after.save(ROOT / path)
                continue
            dst = OUT / path
            dst.parent.mkdir(parents=True, exist_ok=True)
            after.save(dst)
            before = korean(path)
            if path.endswith("siege_ui_layout_ref.png"):
                ## The whole picture first, then its text areas enlarged.
                pairs.append((path, before, after))
                for tag, box in [("위 띠", (0, 0, 1400, 72)), ("아래 띠", (0, 848, 1671, 941)),
                                 ("왼쪽 위", (0, 80, 290, 545)), ("왼쪽 아래", (0, 545, 290, 845)),
                                 ("오른쪽 위", (1360, 75, 1671, 500)), ("오른쪽 아래", (1360, 500, 1671, 845)),
                                 ("가운데", (540, 320, 1010, 840))]:
                    pairs.append((f"{path} ({tag})", before.crop(box), after.crop(box)))
            else:
                pairs.append((path, before, after))
        if not args.apply:
            sheet(f"compare_{group}.jpg", pairs)


if __name__ == "__main__":
    main()
