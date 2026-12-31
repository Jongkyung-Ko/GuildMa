#!/usr/bin/env python3
"""Build the sharp siege map tiles and the matching breached gate patches.

    python3 tools/build_siege_map_hires.py MODEL_DIR WORK_DIR

MODEL_DIR holds realesrgan-x4plus.param/.bin (Real-ESRGAN release v0.2.5.0, ncnn build).
WORK_DIR keeps the slow 4x redraws, so a second run only repeats the repairs and the export.
Reads the painted maps in assets/backgrounds/siege and writes hires/ and breach/*_4x.webp.
Needs ncnn, numpy, opencv-python and Pillow. About 20 minutes per map on two CPU cores.
"""
import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "assets/backgrounds/siege"
TABLE = ROOT / "data/siege/gate_breach_patches.json"
UP = 4
GRID = (4, 2)
BORDER = 16
SS = 4  # supersampling of drawn shapes


def redraw(im: np.ndarray, model_dir: str, tile: int, shift: int, pad=12) -> np.ndarray:
    import ncnn

    net = ncnn.Net()
    net.load_param(f"{model_dir}/realesrgan-x4plus.param")
    net.load_model(f"{model_dir}/realesrgan-x4plus.bin")
    h, w, _ = im.shape
    padded = np.pad(im, ((pad, pad), (pad, pad), (0, 0)), "reflect")
    out = np.zeros((h * UP, w * UP, 3), np.float32)
    p = pad * UP
    cuts = lambda n: sorted({0, n, *range(shift or tile, n, tile)})
    ys, xs = cuts(h), cuts(w)
    for y, y1 in zip(ys, ys[1:]):
        for x, x1 in zip(xs, xs[1:]):
            part = np.ascontiguousarray(padded[y:y1 + 2 * pad, x:x1 + 2 * pad].transpose(2, 0, 1))
            ex = net.create_extractor()
            ex.input("data", ncnn.Mat(part).clone())
            _, res = ex.extract("output")
            res = np.array(res).transpose(1, 2, 0)
            out[y * UP:y1 * UP, x * UP:x1 * UP] = res[p:p + (y1 - y) * UP, p:p + (x1 - x) * UP]
    return out


def upscale(src: Image.Image, dst: Path, model_dir: str) -> Image.Image:
    """4x redraw in tiles. Neighbouring tiles can invent different texture, so the area around
    their borders comes from a second pass whose tiles are moved by half a tile."""
    if dst.exists():
        return Image.open(dst).convert("RGB")
    im = np.asarray(src.convert("RGB"), np.float32) / 255
    h, w, _ = im.shape
    if max(h, w) <= 320:
        out = redraw(im, model_dir, 320, 0)
    else:
        tile, fade = 192, 40
        first = dst.with_name(dst.stem + "_first.png")
        if first.exists():
            out = np.asarray(Image.open(first).convert("RGB"), np.float32) / 255
        else:
            out = redraw(im, model_dir, tile, 0)
        second = redraw(im, model_dir, tile, tile // 2)

        def inside(n):  # 0 on a border of the first pass, 1 well inside a tile
            at = (np.arange(n * UP) + 0.5) / UP
            gap = np.full(n * UP, 1e9)
            for cut in range(tile, n, tile):
                gap = np.minimum(gap, np.abs(at - cut))
            t = np.clip((gap - 4) / fade, 0, 1)
            return t * t * (3 - 2 * t)

        k = np.minimum(inside(h)[:, None], inside(w)[None])[..., None].astype(np.float32)
        out = out * k + second * (1 - k)
    img = Image.fromarray((out.clip(0, 1) * 255 + 0.5).astype("uint8"))
    img.save(dst)
    return img


# --- Repairs of the human castle. All numbers are pixels of the 4x map. ---

MIRROR = 835.4 * UP  # the front gate is symmetric around this column
EAST = 3873  # the east walkway is the west one, moved by this


def shape(box, draw) -> Image.Image:
    x0, y0, x1, y1 = box
    big = Image.new("RGBA", ((x1 - x0) * SS, (y1 - y0) * SS))
    draw(ImageDraw.Draw(big), lambda pts: [((x - x0) * SS, (y - y0) * SS) for x, y in pts])
    return big.convert("RGBa").resize((x1 - x0, y1 - y0), Image.LANCZOS).convert("RGBA")


def front_stairs(im: Image.Image) -> None:
    """The wall walk ended at the side parapet of the gatehouse: open it with a flight of stairs."""
    at = lambda px, py: (2720 + px / 1.8, 2400 + py / 1.8)
    mix = lambda a, b, t: (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
    back, front = (at(128, 347), at(238, 262)), (at(128, 412), at(238, 368))

    def stairs(d, to):
        n = 4
        for i in range(n):
            bl, br = mix(*back, i / n), mix(*back, (i + 1) / n)
            fl, fr = mix(*front, i / n), mix(*front, (i + 1) / n)
            x0, x1, w = bl[0], br[0], br[0] - bl[0]
            top, lip = br[1], fr[1]
            box4 = lambda u, v, y0, y1: to([(x0 + w * u, y0), (x0 + w * v, y0), (x0 + w * v, y1), (x0 + w * u, y1)])
            d.polygon(box4(0, 1.03, lip, fl[1] + 2), fill=(140, 122, 112, 255))  # stone face of the step
            d.polygon(box4(0, 1.03, top, lip), fill=(243, 206, 168, 255))
            for k in range(5):  # the next step throws a soft shadow
                d.polygon(box4(0.66 + k * 0.07, 1.03, top, lip), fill=(228 - k * 11, 188 - k * 11, 152 - k * 10, 255))
            d.polygon(box4(0, 0.13, top, lip), fill=(255, 235, 208, 255))
            joint = top + (lip - top) * (0.38 if i % 2 else 0.62)
            d.line(to([(x0 + w * 0.13, joint), (x1, joint)]), fill=(196, 156, 124, 255), width=4)
            d.line(to([(x0, lip), (x1, lip)]), fill=(255, 238, 216, 255), width=4)
            d.line(to([(x0, top), (x1, top)]), fill=(126, 100, 86, 255), width=4)
            d.line(to([(x0, top), (x0, fl[1] + 2)]), fill=(126, 100, 86, 255), width=4)

    box = (2780, 2530, 2870, 2640)
    flight = shape(box, stairs).filter(ImageFilter.GaussianBlur(0.7))
    cap = [at(*p) for p in ((196, 333), (214, 328), (256, 364), (256, 470), (100, 470), (100, 398), (196, 398))]
    in_front = np.asarray(shape(box, lambda d, to: d.polygon(to(cap), fill=(255,) * 4)).getchannel("A")) / 255
    arr = np.asarray(flight).copy()
    arr[..., 3] = arr[..., 3] * (1 - in_front)
    flight = Image.fromarray(arr)
    im.paste(flight, box[:2], flight)
    other = flight.transpose(Image.FLIP_LEFT_RIGHT)
    im.paste(other, (round(2 * MIRROR) - box[2], box[1]), other)


def carry_walk(a: np.ndarray, x0, x1, y0, y1, from_y, fade_top, fade_bottom) -> None:
    h, w = y1 - y0, x1 - x0
    src = a[from_y:from_y + h, x0:x1].copy()
    yy, xx = np.arange(h)[:, None], np.arange(w)[None]
    k = np.clip((yy + 1) / fade_top, 0, 1) * np.clip((h - yy) / fade_bottom, 0, 1)
    k = (k * np.clip((xx + 1) / 3, 0, 1) * np.clip((w - xx) / 3, 0, 1))[..., None]
    a[y0:y1, x0:x1] = a[y0:y1, x0:x1] * (1 - k) + src * k


def side_walks(im: Image.Image) -> Image.Image:
    """A sill crossed the walk above and below the deck of both side gates."""
    a = np.asarray(im).astype(float)
    for dx in (0, EAST):
        carry_walk(a, 1379 + dx, 1431 + dx - (16 if dx else 0), 1197, 1290, 1100, 4, 50)
        carry_walk(a, 1373 + dx, 1431 + dx, 1762, 1864, 1870, 50, 4)
    return Image.fromarray(a.clip(0, 255).astype("uint8"))


def soften_shadow_edge(im: Image.Image, x, y0, y1, wide=70, near=34) -> Image.Image:
    """Turn a ruler-straight shadow border into a slow fade, keeping the grass and paving.
    wide and near are the reach of the fade on the lit side and towards the wall."""
    a = np.asarray(im).astype(np.float32)
    part = a[y0:y1, x - wide - 12:x + near + 12]
    rows = np.stack([np.median(part[max(0, y - 50):y + 51], 0) for y in range(y1 - y0)])
    tone = cv2.blur(rows, (3, 41))  # light of the ground without its texture
    lo, hi = np.median(tone[:, :12], 1, keepdims=True), np.median(tone[:, -12:], 1, keepdims=True)
    t = np.linspace(0, 1, wide + near)[None, :, None]
    want = lo + (hi - lo) * (t * t * (3 - 2 * t))
    gain = (want / np.maximum(tone[:, 12:-12], 1)).clip(0.6, 1.6)
    n = np.arange(y1 - y0)
    ends = np.clip(np.minimum(n + 1, y1 - y0 - n) / 30, 0, 1)[:, None, None]
    a[y0:y1, x - wide:x + near] *= 1 + (gain - 1) * ends
    return Image.fromarray(a.clip(0, 255).astype("uint8"))


# The same edges beside the upper wall in the collapsed art: it must match when a gate falls.
RUIN_EDGES = {"human_west": [(1280, 900, 1180)], "human_east": [(5115, 950, 1110), (5160, 1090, 1205)]}
SHADOW_EDGES = [(1280, 900, 1205), (1208, 1500, 1720), (1276, 2005, 2340), (5115, 950, 1110), (5160, 1090, 1205), (5136, 1500, 1720), (5143, 2005, 2210)]


# Crisp tower head of the south-west corner tower, traced at 3x from (1730, 2310).
HEAD = [(112, 600), (120, 548), (150, 505), (200, 465), (258, 440), (380, 416), (440, 414), (600, 432), (700, 485), (745, 540), (750, 590), (748, 790), (570, 905), (292, 905), (150, 825), (108, 745)]
POLE = [(395, 125), (372, 95), (385, 62), (425, 58), (447, 90), (440, 125), (434, 290), (450, 425), (380, 425), (392, 290)]
FLAG = [(415, 128), (480, 134), (545, 155), (640, 155), (724, 138), (643, 215), (727, 265), (640, 288), (540, 280), (425, 290)]
# left, right, top and bottom of each tower head at the side gates
HEADS = {
    "west": [(1110, 1288, 1188, 1340), (1461, 1642, 1188, 1340), (1102, 1283, 1710, 1858), (1460, 1640, 1710, 1858)],
    "east": [(5044, 5222, 1188, 1340), (5387, 5573, 1190, 1343), (5040, 5224, 1709, 1852), (5398, 5582, 1716, 1858)],
}


def tower_head(im: Image.Image) -> Image.Image:
    box = (1730, 2310, 2010, 2680)
    to_map = lambda pts: [(1730 + x / 3, 2310 + y / 3) for x, y in pts]
    alpha = shape(box, lambda d, to: [d.polygon(to(to_map(p)), fill=(255,) * 4) for p in (HEAD, POLE, FLAG)]).getchannel("A")
    head = im.crop(box).convert("RGBA")
    head.putalpha(alpha.filter(ImageFilter.GaussianBlur(0.6)))
    return head


def wipe_flag(im: Image.Image, spot) -> Image.Image:
    """Remove the old flag and pole, which the new ones do not cover exactly."""
    left, right, top, _ = spot
    a = np.asarray(im).copy()
    mid = (left + right) // 2
    y0, y1, x0, x1 = top - 112, top + 6, mid - 22, mid + 104
    part = a[max(y0, 0):y1, x0:x1]
    p = part.astype(int)
    flag = np.zeros(p.shape[:2], bool)
    flag[20:92, 14:126] = True
    blue = (p[..., 2] > p[..., 1] + 22) & (p[..., 2] > p[..., 0] + 22) & flag
    white = (p.min(2) > 185) & flag
    white[:, 112:] = False
    pole = np.zeros_like(flag)
    pole[12:, 7:36] = True
    grow = lambda m, k: cv2.dilate(m.astype("uint8") * 255, np.ones((k, k)))
    mask = grow(blue, 17) | grow(white, 13) | grow(pole, 5)
    a[max(y0, 0):y1, x0:x1] = cv2.inpaint(part.copy(), mask, 5, cv2.INPAINT_TELEA)
    return Image.fromarray(a)


def put_head(im: Image.Image, head: Image.Image, spot) -> None:
    left, right, top, bottom = spot
    sx, sy = (right - left + 4) / (642 / 3), (bottom - top + 4) / (491 / 3)
    new = head.convert("RGBa").resize((round(head.width * sx), round(head.height * sy)), Image.LANCZOS).convert("RGBA")
    ox, oy = round(left - 2 - 108 / 3 * sx), round(top - 2 - 414 / 3 * sy)
    im.paste(new, (ox, oy), new)


def repair_human(im: Image.Image) -> tuple:
    im = im.copy()
    head = tower_head(im)
    front_stairs(im)
    im = side_walks(im)
    spots = HEADS["west"] + HEADS["east"]
    for spot in spots:
        im = wipe_flag(im, spot)
    for edge in SHADOW_EDGES:
        im = soften_shadow_edge(im, *edge)
    for spot in spots:
        put_head(im, head, spot)
    return im, head


# --- Export ---

# The old elf patch began below the tip of a flag: (new top, rows added above).
GROW = {"elf_west": (246, 10)}
# Flags left hanging in the air once their tower is gone, as map rectangles to cover with the ruined art.
WIPE = {"human_west": [(286, 262, 338, 294), (370, 262, 419, 304)], "human_east": [(1354, 262, 1402, 294)], "elf_west": [(288, 248, 346, 286)]}

def save_tiles(im: Image.Image, race: str) -> None:
    out = ART / "hires"
    out.mkdir(exist_ok=True)
    a = np.pad(np.asarray(im), ((BORDER, BORDER), (BORDER, BORDER), (0, 0)), "edge")
    tw, th = im.width // GRID[0], im.height // GRID[1]
    for y in range(GRID[1]):
        for x in range(GRID[0]):
            t = a[y * th:(y + 1) * th + 2 * BORDER, x * tw:(x + 1) * tw + 2 * BORDER]
            Image.fromarray(t).save(out / f"{race}_{x}_{y}.webp", quality=93, method=6)


def main(model_dir: str, work: Path) -> None:
    work.mkdir(parents=True, exist_ok=True)
    table = json.loads(TABLE.read_text(encoding="utf-8"))
    for race, gates in table["races"].items():
        name = "" if race == "human" else f"_{race}"
        im = upscale(Image.open(ART / f"siege_battlefield_map{name}.png"), work / f"full{name}.png", model_dir)
        plain, head = im, None
        if race == "human":
            im, head = repair_human(im)
            im.save(work / "human_repaired.png")
        save_tiles(im, race)
        ruined = Image.open(ART / f"siege_battlefield_map{name}_breached.png").convert("RGB")
        for spec in gates.values():
            stem = Path(spec["path"]).stem.removesuffix("_4x")
            alpha = Image.open(ART / f"breach/{stem}.png").getchannel("A")
            if stem in GROW:
                spec["y"], add = GROW[stem]
                spec["h"] = alpha.height + add
                grown = Image.new("L", (alpha.width, spec["h"]))
                grown.paste(alpha, (0, add))
                alpha = grown
            x, y, w, h = (spec[k] for k in "xywh")
            art = upscale(ruined.crop((x, y, x + w, y + h)), work / f"{stem}_4x.png", model_dir)
            if stem in RUIN_EDGES:
                field = plain.copy()
                field.paste(art, (x * UP, y * UP))
                if stem == "human_east":  # one tower of this gate survives
                    field = wipe_flag(field, HEADS["east"][0])
                for edge in RUIN_EDGES[stem]:
                    field = soften_shadow_edge(field, *edge)
                if stem == "human_east":
                    put_head(field, head, HEADS["east"][0])
                art = field.crop((x * UP, y * UP, (x + w) * UP, (y + h) * UP))
            alpha = alpha.resize(art.size, Image.BICUBIC)
            for x0, y0, x1, y1 in WIPE.get(stem, []):
                cover = Image.new("L", art.size)
                box = [(x0 - x) * UP + 8, (y0 - y) * UP + 8, (x1 - x) * UP - 8, (y1 - y) * UP - 8]
                ImageDraw.Draw(cover).rectangle(box, fill=255)
                alpha = ImageChops.lighter(alpha, cover.filter(ImageFilter.GaussianBlur(4)))
            art = art.convert("RGBA")
            art.putalpha(alpha)
            art.save(ART / f"breach/{stem}_4x.webp", quality=93, method=6, exact=True)
            spec["path"] = f"res://assets/backgrounds/siege/breach/{stem}_4x.webp"
    TABLE.write_text(json.dumps(table, ensure_ascii=False, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main(sys.argv[1], Path(sys.argv[2]))
