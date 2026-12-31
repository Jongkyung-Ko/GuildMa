#!/usr/bin/env python3
"""Paint the warehouse left of the guild hall into every village plate.

Usage: paint_warehouse.py ORIGINAL_PLATES_DIR OUTPUT_DIR
ORIGINAL_PLATES_DIR holds the plates WITHOUT the warehouse
(git show 11aeed4:assets/backgrounds/villages/<id>.png, and town_bg.png).
All coordinates are on the 1280x720 design plate.
"""
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageStat

ROOT = Path(__file__).resolve().parents[2]
SPRITE = ROOT / "assets/sprites/buildings/warehouse.png"
SNOWY = {"frostheim": 0.92, "gravehall": 0.7, "stoneguard": 0.82}
# box = where the 130x130 sprite lands; front = painted things that stand before the building.
SNOW_TONE = {"stoneguard": (206, 214, 230), "gravehall": (150, 170, 205)}
TREE = [(372, 278), (393, 290), (402, 310), (406, 334), (343, 336), (346, 314), (355, 294)]


def tree(dx, dy):
    return [(x + dx, y + dy) for x, y in TREE]


PLACE = {"box": (246, 214, 132), "ref": (60, 160, 270, 325), "front": TREE}
# These plates paint the town at another height or size.
PLACE_BY_VILLAGE = {
    "abyssgate": {"box": (279, 259, 127), "ref": (88, 210, 290, 367), "front": tree(32, 28)},
    "moonshadow": {"box": (243, 270, 129), "ref": (67, 224, 272, 378), "front": tree(3, 60)},
    "stoneguard": {"box": (317, 250, 112), "ref": (162, 202, 338, 346), "front": []},
}


# Street lamp that stands before the building: lantern center, half size, pole left/right, foot.
LAMP = {
    "elderwood": (279.6, 270.6, 7.6, 9.6, 277, 282, 332),
    "frostheim": (280.0, 272.0, 7.6, 9.6, 277.5, 281, 332),
    "gravehall": (280.0, 273.6, 6.8, 9.2, 277.5, 281, 332),
    "mistfall": (284.3, 276.0, 5.4, 9.6, 281.5, 287.5, 332),
    "deadcrown": (280.6, 273.0, 6.8, 9.6, 278, 283, 332),
    "demonfall": (281.7, 275.4, 6.4, 9.6, 279, 285, 332),
    "abyssgate": (315.4, 315.6, 6.6, 8.6, 312.3, 318, 372),
    "moonshadow": (278.0, 328.0, 6.4, 8.6, 275.7, 280.8, 386),
    "stoneguard": (342.0, 297.0, 6.4, 8.8, 339.7, 345.2, 350),
}
# Tip above the lantern: left, right, top.
STEM = {
    "elderwood": (277, 281.5, 241), "frostheim": (278.3, 282, 241), "gravehall": (278, 281.5, 262),
    "mistfall": (283.6, 285, 259), "deadcrown": (279.8, 281.4, 244), "demonfall": (280.4, 282, 246),
    "abyssgate": (314.4, 316, 295), "moonshadow": (276.6, 278.4, 303), "stoneguard": (340.6, 343.4, 281),
}
# How far the paint is washed out, and the haze laid over it.
WASH = {"mistfall": 0.55, "deadcrown": 0.5, "gravehall": 0.3, "demonfall": 0.15}
HAZE = {"mistfall": ((112, 118, 114), 0.12), "gravehall": ((138, 156, 190), 0.06)}


def clean_sprite():
    """Drop the baked checkerboard and the pale rim around the sprite."""
    img = Image.open(SPRITE).convert("RGBA")
    mask = img.getchannel("A").point(lambda a: 255 if a >= 216 else 0)
    mask = mask.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MedianFilter(3))
    img.putalpha(mask)
    return img


def grade(sprite, gain, lift, snow, village):
    out = sprite.copy()
    # Stoneguard's roofs show dark tiles between patches of snow.
    rng = random.Random(11)
    patches = Image.new("L", (33, 44))
    patches.putdata([rng.randrange(256) for _ in range(33 * 44)])
    patches = patches.resize(sprite.size, Image.BILINEAR).load()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            roof = b > r + 4 and y < 76
            k = (1.35, 1.38, 1.55) if roof else (1.75, 1.42, 1.25)
            c = [r * k[0] + 6, g * k[1] + 4, b * k[2] + 4]
            c = [min(255.0, max(0.0, v * m + a)) for v, m, a in zip(c, gain, lift)]
            grass = y > 80 and g >= r and g > b + 6
            tone = SNOW_TONE.get(village, (232, 240, 255))
            if snow and (grass or (roof and (village != "stoneguard" or patches[x, y] > 104))):
                # A smooth cover that only hints at the tiles below.
                light = 0.84 + 0.16 * min(1.0, (r + g + b) / 230)
                c = [v * (1 - snow) + w * light * snow for v, w in zip(c, tone)]
            elif grass and village not in ("elderwood", "town_bg", "mistfall"):
                c = [(c[0] + c[1] + c[2]) / 3 * m for m in (1.0, 0.92, 0.9)]
            wash = WASH.get(village, 0.0)
            grey = sum(c) / 3
            c = [v + (grey - v) * wash for v in c]
            if village in HAZE:
                fog, amount = HAZE[village]
                c = [v + (w - v) * amount for v, w in zip(c, fog)]
            px[x, y] = tuple(int(v) for v in c) + (a,)
    return out


def leaves_only(plate, region):
    """Keep the leafy part of a region, so the tree keeps its own outline."""
    r, g, b = plate.split()
    green = ImageChops.subtract(g, ImageChops.blend(r, b, 0.5)).point(lambda v: 255 if v > 0 else 0)
    solid = green.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MedianFilter(3))
    return ImageChops.multiply(solid, region.filter(ImageFilter.MaxFilter(7)))


def paint(plate, village, ref):
    p = PLACE_BY_VILLAGE.get(village, PLACE)
    s = plate.width / 1280
    big = lambda pts: [(x * s, y * s) for x, y in pts]
    here = ImageStat.Stat(plate.crop([int(v * s) for v in p["ref"]]))
    snow = SNOWY.get(village, 0.0)
    # Match contrast and brightness of the blacksmith next door, so fog and night reach the new building too.
    gain = [b / a for a, b in zip(ref.stddev, here.stddev)]
    lift = [mb - ma * g for ma, mb, g in zip(ref.mean, here.mean, gain)]
    if village in ("frostheim", "stoneguard"):  # Snow skews the numbers. The wood itself stays wood.
        gain, lift = [0.82, 0.86, 0.95], [0, 0, 6]
    x, y, size = p["box"]
    px = round(size * s)
    sprite = grade(clean_sprite(), gain, lift, snow, village)
    sprite = sprite.resize((520, 520), Image.NEAREST).resize((px, px), Image.LANCZOS)

    front = Image.new("L", plate.size, 0)
    d = ImageDraw.Draw(front)
    if p["front"]:
        d.polygon(big(p["front"]), fill=255)
        if village in ("abyssgate", "moonshadow", "elderwood", "town_bg"):
            front = leaves_only(plate, front)
            d = ImageDraw.Draw(front)
    lx, ly, rx, ry, left, right, foot = LAMP.get(village, LAMP["elderwood"])
    d.ellipse(big([(lx - rx, ly - ry), (lx + rx, ly + ry)]), fill=255)
    d.rectangle(big([(left, ly), (right, foot)]), fill=255)
    tip = STEM.get(village, STEM["elderwood"])
    d.rectangle(big([(tip[0], tip[2]), (tip[1], ly)]), fill=255)
    d.rectangle(big([(left, foot - 20), (left + 5.5, foot)]), fill=255)
    behind = ImageChops.invert(front)

    # Contact shadow on the ground, falling to the lower right like the rest of the plate.
    k = size / 130
    shade = Image.new("L", plate.size, 0)
    ground = [(12, 88), (72, 118), (120, 88), (128, 92), (78, 126), (12, 96)]
    ImageDraw.Draw(shade).polygon(big([(x + a * k, y + b * k) for a, b in ground]), fill=150)
    shade = ImageChops.multiply(shade.filter(ImageFilter.GaussianBlur(2.5 * s)), behind)
    out = Image.composite(Image.new("RGB", plate.size, (14, 14, 26)), plate, shade)

    mask = Image.new("L", plate.size, 0)
    layer = Image.new("RGB", plate.size)
    at = (round(x * s), round(y * s))
    layer.paste(sprite.convert("RGB"), at)
    mask.paste(sprite.getchannel("A"), at)
    return Image.composite(layer, out, ImageChops.multiply(mask, behind))


def main():
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    e = Image.open(src / "elderwood.png").convert("RGB")
    s = e.width / 1280
    ref = ImageStat.Stat(e.crop([int(v * s) for v in PLACE["ref"]]))
    for f in sorted(src.glob("*.png")):
        paint(Image.open(f).convert("RGB"), f.stem, ref).save(dst / f.name, optimize=True)


if __name__ == "__main__":
    main()
