#!/usr/bin/env python3
"""Replace Korean text painted into UI images with English.

    python3 tools/build_i18n_art.py            # previews + comparison sheets in tools/i18n_preview/
    python3 tools/build_i18n_art.py --apply    # overwrite the originals (only after the owner approves)

Needs Pillow, numpy and opencv-python. Sizes and paths never change.
"""
import argparse
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "tools/i18n_preview"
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
            text("South Defend", (398, 605, 518, 643), (390, 606, 550, 643), 25, (236, 208, 150), shadow=True),
            text("East Breach", (672, 605, 794, 643), (664, 606, 820, 643), 25, (236, 208, 150), shadow=True),
            text("Lord Buffs", (372, 772, 492, 808), (366, 772, 498, 808), 26, (243, 214, 150), shadow=True),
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
    ## Each row blends from the clean pixel left of the text to the one right of it.
    left = img[y0:y1, max(0, x0 - 3):x0, :3].astype(float).mean(axis=1)
    right = img[y0:y1, x1:x1 + 3, :3].astype(float).mean(axis=1)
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


def build(path: str, specs: list) -> Image.Image:
    src = Image.open(ROOT / path)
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
            k = min(w / im.width, (200 if len(pairs) > 8 else 760) / im.height, 4.0)
            ims.append(im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS))
        cells.append((path, wide, ims))
    cols = 1 if len(cells) < 8 else 2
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
    S.save(OUT / name)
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
            before = Image.open(ROOT / path)
            if path.endswith("siege_ui_layout_ref.png"):
                ## The game only shows the top and bottom strips of this picture.
                for tag, box in [("위 띠", (0, 0, 960, 66)), ("아래 띠", (0, 848, 1671, 941))]:
                    pairs.append((f"{path} ({tag})", before.crop(box), after.crop(box)))
            else:
                pairs.append((path, before, after))
        if not args.apply:
            sheet(f"compare_{group}.png", pairs)


if __name__ == "__main__":
    main()
