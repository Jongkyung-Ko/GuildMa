#!/usr/bin/env python3
"""Builds the hunting-ground battle backgrounds from the game's own paintings.

    python3 tools/hunt_backgrounds/build.py            # all
    python3 tools/hunt_backgrounds/build.py storm_ridge

Writes assets/backgrounds/hunts/<name>.png (1280x720). The result is the same on every run.
After changing a layout, update GROUND_ROWS in scripts/combat/combat_field_bounds.gd too.
"""
import sys

import cv2
import numpy as np

from parts import ROOT, painting, part

W, H = 1280, 720
OUT = ROOT / "assets/backgrounds/hunts"
YY, XX = np.mgrid[0:H, 0:W].astype(np.float32)
Y2, X2 = YY // 2 * 2, XX // 2 * 2  # The same in the paintings' 2 px steps.


def rgb(text):
    return np.array([int(text[i:i + 2], 16) for i in (4, 2, 0)], np.float32)


def noise(rng, scale, octaves=4, w=W, h=H):
    """Smooth 0..1 noise in steps of 2 px, like the paintings' own pixels."""
    out, amp = np.zeros((h // 2, w // 2), np.float32), 1.0
    for _ in range(octaves):
        cells = rng.random((max(2, int(h / scale) + 2), max(2, int(w / scale) + 2))).astype(np.float32)
        out += amp * cv2.resize(cells, (w // 2, h // 2), interpolation=cv2.INTER_CUBIC)
        scale, amp = scale / 2, amp * 0.55
    out = (out - out.min()) / (out.max() - out.min())
    return cv2.resize(out, (w, h), interpolation=cv2.INTER_NEAREST)


def patch(name, box):
    """A piece of ground with the painting's own lighting taken out."""
    x0, y0, x1, y1 = box
    src = painting(name)[y0:y1, x0:x1].astype(np.float32)
    low = cv2.GaussianBlur(src, (0, 0), 45)
    return np.clip(src * (src.mean((0, 1)) / np.maximum(low, 1)), 0, 255)


def quilt(src, rng, block=72, lap=24):
    """Covers the screen with pieces of src, joined along the least visible seam."""
    step = block - lap
    big = np.zeros((H + block, W + block, 3), np.float32)
    sh, sw = src.shape[:2]
    for y in range(0, H, step):
        for x in range(0, W, step):
            best, best_err = None, 1e18
            for _ in range(60):
                sy, sx = rng.integers(0, sh - block + 1), rng.integers(0, sw - block + 1)
                b = src[sy:sy + block, sx:sx + block]
                err = 0.0
                if x:
                    err += ((b[:, :lap] - big[y:y + block, x:x + lap]) ** 2).sum()
                if y:
                    err += ((b[:lap] - big[y:y + lap, x:x + block]) ** 2).sum()
                if err < best_err:
                    best, best_err = b, err
            keep = np.ones((block, block), np.float32)
            old = big[y:y + block, x:x + block]
            diff = ((best - old) ** 2).sum(2)
            if x:
                keep *= _seam(diff[:, :lap], block, lap)
            if y:
                keep *= _seam(diff[:lap].T, block, lap).T
            keep = keep[:, :, None]
            big[y:y + block, x:x + block] = best * keep + old * (1 - keep)
    return big[:H, :W]


def _seam(cost, block, lap):
    c = cost.copy()
    for i in range(1, block):
        left = np.r_[1e18, c[i - 1, :-1]]
        right = np.r_[c[i - 1, 1:], 1e18]
        c[i] += np.minimum(np.minimum(left, right), c[i - 1])
    keep = np.ones((block, block), np.float32)
    j = int(c[-1].argmin())
    for i in range(block - 1, -1, -1):
        keep[i, :j] = 0
        if i:
            lo = max(0, j - 1)
            j = lo + int(c[i - 1, lo:j + 2].argmin())
    return keep


def tone(img, dark, light, mix=1.0, gamma=1.0):
    """Recolours by brightness, from dark to light."""
    g = (img @ np.array([0.114, 0.587, 0.299], np.float32) / 255.0) ** gamma
    g = g[..., None]
    return img * (1 - mix) + (rgb(dark) * (1 - g) + rgb(light) * g) * mix


def sky(stops, x0=0, flip=False, y0=0, height=230, contrast=1.0):
    """The title screen's clouds in other colours. stops: [(brightness, colour)]."""
    src = painting("sky")[y0:y0 + height * 2:2, x0:x0 + W * 2:2].astype(np.float32)
    if flip:
        src = src[:, ::-1]
    g = src @ np.array([0.2, 0.5, 0.3], np.float32)
    lo, hi = np.percentile(g, 1), np.percentile(g, 99)
    g = np.clip(((g - lo) / (hi - lo) - 0.5) * contrast + 0.5, 0, 1)
    at = [s[0] for s in stops]
    cols = np.array([rgb(s[1]) for s in stops])
    out = np.zeros((H, W, 3), np.float32)
    band = np.dstack([np.interp(g, at, cols[:, c]) for c in range(3)])
    out[:band.shape[0]] = band
    out[band.shape[0]:] = band[-1]
    return out


def lay(img, top, mask):
    m = mask.astype(np.float32)
    m = m[..., None] if m.ndim == 2 else m
    return img * (1 - m) + top * m


def ridge(img, rng, base, rise, scale, texture, jag=0.0):
    """Hills or cliffs: fills everything below a noisy skyline."""
    line = np.interp(np.arange(W), np.linspace(0, W, int(W / scale) + 2), rng.random(int(W / scale) + 2))
    fine = np.repeat(rng.random(W // 4 + 1), 4)[:W]
    top = base - rise * line - jag * fine
    top = (top // 2) * 2
    return lay(img, texture, YY >= top[None, :]), top


def put(img, name, x, foot, scale=1.0, flip=False, look=None, shadow=0.45, fade=0.0, fade_to="000000", land=None):
    """Stands a prop with its foot at (x, foot). x is its middle."""
    p = part(name)
    if scale != 1.0:
        p = cv2.resize(p, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA if scale < 1 else cv2.INTER_NEAREST)
    if flip:
        p = p[:, ::-1]
    col, a = p[:, :, :3].astype(np.float32), p[:, :, 3].astype(np.float32) / 255
    if look:
        col = look(col)
    if fade:
        col = col * (1 - fade) + rgb(fade_to) * fade
    h, w = a.shape
    if shadow:
        if name.startswith("log"):  # A log lies down, so its shadow has its own outline.
            r = cv2.warpAffine(a, np.float32([[1, 0, x - w / 2 + 5], [0, 1, foot - h + 8]]), (W, H))
            dark = cv2.GaussianBlur(r, (0, 0), 2.5) * 1.1
        else:
            dark = np.clip(1.25 - ((XX - x - w * 0.06) / (w * 0.56)) ** 2 - ((YY - foot + 3) / max(7.0, w * 0.13)) ** 2, 0, 1)
        if land is not None:
            dark = dark * land
        img = img * (1 - shadow * dark)[..., None]
    x0, y0 = int(x - w / 2), int(foot - h)
    cx0, cy0, cx1, cy1 = max(0, x0), max(0, y0), min(W, x0 + w), min(H, y0 + h)
    if cx1 <= cx0 or cy1 <= cy0:
        return img
    sub = np.s_[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0]
    out = img.copy()
    out[cy0:cy1, cx0:cx1] = lay(img[cy0:cy1, cx0:cx1], col[sub], a[sub])
    return out


def stand(img, props, **common):
    """Props from back to front: (name, x, foot, {options})."""
    for name, x, foot, *opt in sorted(props, key=lambda q: q[2]):
        img = put(img, name, x, foot, **{**common, **(opt[0] if opt else {})})
    return img


def glow(img, x, y, r, colour, power=0.5, squash=1.0):
    d = np.sqrt((XX - x) ** 2 + ((YY - y) / squash) ** 2) / r
    return img + rgb(colour) * (power * np.clip(1 - d, 0, 1) ** 2)[..., None]


def light(img, edge=0.45, centre=(640, 400), size=(760, 470), colour="000000"):
    d = ((XX - centre[0]) / size[0]) ** 2 + ((YY - centre[1]) / size[1]) ** 2
    k = np.clip((d - 0.35) / 1.1, 0, 1)[..., None] * edge
    return img * (1 - k) + rgb(colour) * k


def fog(img, rng, colour, amount, top, bottom, scale=260):
    band = np.clip((YY - top) / 50, 0, 1) * np.clip((bottom - YY) / 70, 0, 1)
    n = np.clip(noise(rng, scale, 3) * 1.7 - 0.45, 0, 1)
    k = np.round(n * band * 10) / 10 * amount
    k = cv2.GaussianBlur(k, (0, 0), 3)
    return lay(img, np.full_like(img, rgb(colour)), k)


def cracks(rng, centre=(640, 410), reach=(430, 170), cell=78, keep=0.52):
    """Broken-ground lines as a 0..1 mask: cell borders, kept in patches and thinner toward the ends."""
    w, h = W // 2, H // 2
    pts = rng.random((int(W * H / cell ** 2 / 0.6), 2)) * (w, h / 0.6)
    gy, gx = np.mgrid[0:h, 0:w].astype(np.float32)
    jx, jy = (noise(rng, 24, 3)[::2, ::2] - .5) * 16, (noise(rng, 24, 3)[::2, ::2] - .5) * 16
    gx, gy = gx + jx, (gy + jy) / 0.6
    a = np.full((h, w), 1e9, np.float32)
    b = a.copy()
    for px, py in pts:
        d = np.hypot(gx - px, gy - py)
        b = np.where(d < a, a, np.minimum(b, d))
        a = np.minimum(a, d)
    thin = (noise(rng, 190, 3)[::2, ::2] - (1 - keep)) * 9
    fall = 1 - np.hypot((XX[::2, ::2] - centre[0]) / reach[0], (YY[::2, ::2] - centre[1]) / reach[1])
    m = ((b - a) < np.minimum(np.minimum(thin, fall * 5), 2.4)).astype(np.float32)
    m *= 1 - cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((7, 7), np.uint8))  # No holes, only lines.
    return cv2.resize(m, (W, H), interpolation=cv2.INTER_NEAREST)


def scatter(rng, field, soft=0.10):
    """Mask of field > 0 whose border breaks up into tufts instead of a clean line."""
    grain = cv2.resize(rng.random((H // 3, W // 3)).astype(np.float32), (W, H), interpolation=cv2.INTER_NEAREST)
    fine = cv2.resize(rng.random((H // 2, W // 2)).astype(np.float32), (W, H), interpolation=cv2.INTER_NEAREST)
    return field > (grain * .6 + fine * .4 - 0.5) * 2 * soft


def blob(rng, cx, cy, rx, ry, wob=0.55, scale=90):
    """Uneven round shape: below 0 is inside."""
    return ((X2 - cx) / rx) ** 2 + ((Y2 - cy) / ry) ** 2 - 1 + (noise(rng, scale) - 0.5) * 2 * wob


DIRT = lambda: patch("hunt", (470, 200, 800, 440))
GRASS = lambda: patch("meadow", (770, 150, 970, 470))
STONE = lambda: patch("ruins", (430, 330, 850, 560))
CRYPT = lambda: patch("crypt", (400, 270, 880, 520))


def _one_piece(field):
    """Drops crumbs and pin-holes around the main shape of a blob."""
    solid = cv2.morphologyEx((field < 0).astype(np.uint8), cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (19, 19)))
    edge, _ = cv2.findContours(solid, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    solid = cv2.drawContours(np.zeros_like(solid), [max(edge, key=cv2.contourArea)], -1, 1, -1)
    return np.where(solid > 0, np.minimum(field, -.001), np.maximum(field, .001))


def blue_meadow():
    rng = np.random.default_rng(12)
    img = sky([(0, "4f97d8"), (0.35, "79b9e8"), (0.6, "b5def5"), (0.8, "e6f6fc"), (1, "ffffff")], x0=900)
    grass = quilt(GRASS(), rng)
    for base, rise, sc, mix, col in [(128, 50, 150, 0.72, "8fc0d8"), (152, 40, 190, 0.5, "93c79a"), (182, 34, 230, 0.22, "b9d977")]:
        img, _ = ridge(img, rng, base, rise, sc, grass * (1 - mix) + rgb(col) * mix, 3)
    img = stand(img, [("pine_c", x, y, {"scale": s}) for x, y, s in [(70, 168, .5), (112, 176, .6), (330, 160, .42), (365, 165, .5), (905, 162, .45), (940, 170, .55), (1190, 172, .6), (1232, 165, .5)]], fade=0.35, fade_to="a9d4c0", shadow=0.2)
    ground, crest = ridge(img, rng, 206, 14, 200, grass * 1.04, 4)
    path = np.abs(XX - (640 + 120 * np.sin(YY / 95.0))) - (9 + np.maximum(YY - 192, 0) * 0.19) + (noise(rng, 60) - 0.5) * np.clip((YY - 190) * .9, 4, 70)
    img = lay(ground, quilt(DIRT(), rng) * 1.22, scatter(rng, -path, 7) & (YY >= crest[None]))
    img = lay(img, img * (0.90 + 0.24 * cv2.GaussianBlur(noise(rng, 200), (0, 0), 14))[..., None], YY > 206)
    flowers = rng.random((H // 3, W // 3))
    where = cv2.resize(noise(rng, 130), (W // 3, H // 3))
    for lo, col in [(0.0, "f6f3e4"), (0.010, "f2c84b"), (0.018, "7f8df0"), (0.026, "ef8fb0")]:
        f = ((flowers >= lo) & (flowers < lo + 0.0085 * (where > 0.56) + 0.0008)).astype(np.float32)
        f = cv2.copyMakeBorder(cv2.resize(f, None, fx=3, fy=3, interpolation=cv2.INTER_NEAREST), 0, H - H // 3 * 3, 0, W - W // 3 * 3, cv2.BORDER_CONSTANT)
        img = lay(img, np.full_like(img, rgb(col)), f * (YY > 215) * (path > 4))
    look = lambda c: c * 1.25 + 8
    img = stand(img, [
        ("rock_group", 205, 262, {"scale": .8}), ("stone_a", 285, 268), ("rock_mid", 1120, 268), ("stone_c", 1050, 262),
        ("pine_b", 60, 330), ("pine_c", 150, 300, {"scale": 1.1}), ("pine_b", 1235, 345, {"flip": True}),
        ("rock_tall", 120, 440), ("stone_b", 190, 452), ("rock_side", 1180, 470), ("stone_a", 1100, 470),
        ("rock_moss", 90, 690, {"scale": 1.1}), ("rock_mid", 215, 712), ("log_a", 365, 694), ("rock_low", 1190, 700, {"scale": 1.1}), ("stone_c", 1085, 690),
    ], look=look, shadow=0.35)
    return light(glow(img, 640, 380, 620, "fff2b0", 0.10, .6), 0.22, colour="1d3a24")


def twilight_ruins():
    rng = np.random.default_rng(31)
    img = sky([(0, "3a2547"), (0.35, "7a3f5c"), (0.6, "c8654f"), (0.82, "f0a35a"), (1, "ffdd95")], x0=300, y0=380, height=230)
    img = glow(img, 640, 165, 330, "ffb050", 0.55, .6)
    stone = tone(quilt(STONE(), rng), "1c1420", "f5cc98", 0.5) * 1.32
    far = lambda c: tone(c, "2c1a2c", "ffc080", 0.5) * 1.5
    warm = lambda c: tone(c, "1a1016", "e0ac78", 0.72) * 1.08
    wall = lambda c: tone(c, "1a1016", "f0b584", 0.6) * 1.0
    img, _ = ridge(img, rng, 180, 40, 120, np.full_like(img, rgb("6a3a50")), 8)
    img = stand(img, [("pillar_c", 480, 212, {"scale": .8}), ("pillar_c", 800, 212, {"scale": .7, "flip": True}), ("pillar_a", 560, 212, {"scale": .5}), ("pillar_b", 730, 212, {"scale": .45})], look=far, fade=.45, fade_to="a0584f", shadow=0)
    img, _ = ridge(img, rng, 206, 14, 90, stone, 6)
    grass = tone(quilt(GRASS(), rng), "161410", "d8b860", 0.5) * 0.72
    img = lay(img, grass, scatter(rng, noise(rng, 110) - 0.62) & (YY > 212))
    img = stand(img, [
        ("rampart", 90, 232, {"look": wall, "scale": 1.5}), ("rampart", 215, 228, {"look": wall, "scale": 1.5, "flip": True}), ("rampart", 330, 222, {"look": wall, "scale": 1.25}),
        ("rampart", 1000, 222, {"look": wall, "scale": 1.25}), ("rampart", 1115, 228, {"look": wall, "scale": 1.5, "flip": True}), ("rampart", 1235, 232, {"look": wall, "scale": 1.5}),
        ("rock_mid", 405, 236, {"scale": .8}), ("stone_c", 455, 238), ("rock_tall", 925, 236, {"scale": .8}), ("stone_a", 870, 236),
        ("column", 41, 470), ("rock_side", 150, 420), ("stone_c", 212, 424), ("pillar_c", 190, 300), ("banner_b", 1000, 250, {"scale": 1.0, "shadow": 0}), ("banner_b", 290, 244, {"shadow": 0}),
        ("pillar_b", 1150, 420), ("stone_b", 1085, 424), ("rock_side", 1245, 500, {"scale": 1.1}),
        ("pillar_a", 150, 660, {"scale": 1.15}), ("stone_a", 245, 664), ("rock_low", 40, 715, {"scale": 1.2}), ("stone_c", 330, 700),
        ("column", 1239, 720, {"flip": True}), ("pillar_c", 1110, 690, {"scale": 1.1}), ("rock_mid", 1035, 712),
    ], look=warm)
    img = glow(img, 640, 300, 640, "ff9a45", 0.18, .6)
    return light(img, 0.55, colour="160c1c")


def cursed_marsh():
    rng = np.random.default_rng(47)
    img = sky([(0, "26352f"), (0.5, "465a48"), (1, "8c9d74")], x0=1000, flip=True, contrast=.8)
    grass = quilt(GRASS(), rng)
    mud = quilt(DIRT(), rng)
    far = lambda c: tone(c, "1a2420", "7c8d6a", 0.85)
    img, _ = ridge(img, rng, 170, 46, 60, np.full_like(img, rgb("34463a")), 18)
    img = stand(img, [("pine_c", x, 190, {"scale": s}) for x, s in [(30, 1), (190, .8), (395, .9), (700, .7), (905, 1), (1090, .8), (1230, 1.1)]], look=far, fade=.45, fade_to="4a5f4c", shadow=0)
    img = stand(img, [("dead_tree", 300, 206, {"scale": .8}), ("dead_tree", 560, 204, {"scale": .6, "flip": True}), ("dead_tree", 1010, 206, {"scale": .85, "flip": True})], look=lambda c: tone(c, "141c18", "3c4a3c"), fade=.25, fade_to="4a5f4c", shadow=0)
    moss = tone(grass, "10170f", "a3ad58", 0.72) * 0.86
    img, _ = ridge(img, rng, 212, 16, 120, moss, 6)
    img = lay(img, tone(mud, "120f0c", "b59a6c", 0.7) * 0.86, scatter(rng, noise(rng, 130) - 0.52) & (YY > 222))
    pools = [(160, 385, 150, 62), (1135, 335, 150, 50), (250, 640, 215, 62), (985, 668, 250, 52), (600, 226, 130, 17), (40, 540, 110, 50), (1260, 540, 100, 70)]
    glint = np.zeros((H // 2, W // 2), np.uint8)  # Short level streaks of light on the water.
    for _ in range(620):
        gx, gy, n = rng.integers(0, W // 2), rng.integers(0, H // 2), rng.integers(4, 17)
        cv2.line(glint, (int(gx), int(gy)), (int(gx + n), int(gy)), 255, 1)
    glint = cv2.resize(glint, (W, H), interpolation=cv2.INTER_NEAREST).astype(np.float32) / 255
    for cx, cy, rx, ry in pools:
        b = blob(rng, cx, cy, rx, ry, .5, 70)
        img = lay(img, img * 0.45, (b < 0.20) & (b >= 0))
        water = np.full_like(img, rgb("1d332c")) * np.clip(1.12 - b * .28, .8, 1.5)[..., None]
        water = lay(water, np.full_like(img, rgb("7f9f72")), glint * .55)
        water = lay(water, img * .5 + rgb("1d332c") * .5, b > -.07)
        img = lay(img, water, b < 0)
        lily = (noise(rng, 22, 2) > .80) & (b < -0.2)
        img = lay(img, np.full_like(img, rgb("6f9a3c")), lily)
    dank = lambda c: tone(c, "0d120e", "b8c090", 0.8) * 1.0
    bark = lambda c: tone(c, "0e1310", "55604a")
    img = stand(img, [
        ("dead_tree", 120, 318, {"scale": 1.9, "look": bark}), ("dead_tree", 1215, 268, {"scale": 1.6, "flip": True, "look": bark}),
        ("rock_group", 285, 262, {"scale": .8}), ("rock_mid", 905, 246, {"scale": .8}), ("stone_a", 420, 242),
        ("tomb_b", 245, 312), ("tomb_d", 1035, 262), ("log_a", 160, 470), ("stone_b", 262, 440), ("rock_side", 1215, 450), ("stone_c", 1085, 410),
        ("dead_tree", 70, 640, {"scale": 1.45, "flip": True, "look": bark}), ("rock_moss", 75, 718), ("stone_a", 455, 672), ("rock_low", 1215, 716, {"scale": 1.2}),
        ("dead_tree", 1225, 640, {"scale": 1.5, "look": bark}), ("log_c", 760, 760, {"scale": .8}),
    ], look=dank)
    img = fog(img, rng, "93ad74", 0.50, 110, 330)
    img = fog(img, rng, "93ad74", 0.34, 480, 760)
    return light(img, 0.55, colour="0a120c")


def abyss_border():
    rng = np.random.default_rng(58)
    img = sky([(0, "0d0820"), (0.5, "2c1450"), (0.8, "6a2a9a"), (1, "c65cf0")], x0=700)
    rock = tone(quilt(CRYPT(), rng), "0b0816", "b498dc", 0.85) * 1.12
    back = lambda c: tone(c, "0c0818", "6a4a94", 0.9)
    img, _ = ridge(img, rng, 176, 90, 80, rock * 0.38 + rgb("1c0f38") * .6, 22)
    img = stand(img, [("crystal_a", 190, 190, {}), ("crystal_d", 330, 196), ("crystal_b", 1060, 192), ("crystal_d", 930, 196, {"flip": True}), ("crystal_f", 480, 196, {"scale": .8})], fade=.3, fade_to="2c1450", shadow=0)
    img, _ = ridge(img, rng, 212, 16, 90, rock, 10)
    # The rift itself: a torn strip at the back and two arms at the sides.
    line = 118 * np.sin(XX / 300 + 2.2)
    for d in (np.abs(Y2 - (640 + line * .16 + (noise(rng, 70) - .5) * 74)) - (10 + 26 * np.clip(np.abs(XX - 640) / 640, 0, 1)),
              np.abs(X2 - (120 + 46 * np.sin(YY / 60) + (noise(rng, 60) - .5) * 70)) - np.clip((YY - 250) * .14, 0, 40)):
        inside = (YY > 228)
        img = lay(img, img * .35, (d < 9) & inside)
        img = lay(img, np.full_like(img, rgb("7a2fd0")), (d < 2) & inside)
        img = lay(img, np.full_like(img, rgb("e07bff")), (d < 0) & (d > -3) & inside)
        img = lay(img, np.full_like(img, rgb("12062a")), (d < -4) & inside)
        img = img + rgb("8a35e0") * (np.clip(1 - np.maximum(d, 0) / 70, 0, 1) ** 2 * .30 * inside * (d > 0))[..., None]
    c = cracks(rng, (670, 400), (470, 190))
    img = img + rgb("9a45f0") * (cv2.GaussianBlur(c, (0, 0), 7) * .8)[..., None]
    img = lay(img, np.full_like(img, rgb("d08cff")), c * .8)
    dark = lambda k: tone(k, "0c0818", "a48cc8", 0.85) * .95
    cr = {"look": None, "shadow": .2}
    img = stand(img, [
        ("rock_big", 215, 262), ("crystal_c", 300, 266, cr), ("rock_group", 985, 258, {"scale": .9}), ("crystal_f", 1080, 266, {**cr, "scale": 1.3}), ("stone_a", 400, 246), ("stone_c", 890, 244),
        ("rock_side", 40, 340, {"scale": 1.3}), ("rock_wide", 1200, 360, {"scale": 1.2}), ("crystal_a", 1235, 440, cr), ("stone_b", 1090, 352), ("rock_tall", 1160, 500), ("stone_a", 1090, 520),
        ("rock_wide", 45, 600, {"scale": 1.3, "flip": True}), ("crystal_e", 45, 480, {**cr, "scale": 1.2}),
        ("rock_moss", 215, 722, {"scale": 1.1}), ("crystal_d", 320, 716, {**cr, "scale": 1.2}), ("rock_low", 1060, 722), ("crystal_b", 1185, 722, {**cr, "scale": 1.15}), ("rock_mid", 1262, 722, {"scale": 1.2}),
    ], look=dark)
    for x, y in [(300, 220), (1080, 210), (1235, 380), (45, 440), (320, 670), (1185, 650)]:
        img = glow(img, x, y, 150, "a040ff", .38)
    return light(img, 0.5, colour="07040f")


def abyss_shrine():
    rng = np.random.default_rng(66)
    floor = tone(quilt(STONE(), rng), "0a0c18", "a9b4dc", 0.85) * 1.12
    img = np.zeros((H, W, 3), np.float32) + rgb("0c0b1a")
    img = np.maximum(img, tone(np.repeat(np.repeat(noise(rng, 130)[::1, ::1, None], 3, 2), 1, 0) * 90, "08081a", "4a3c86"))
    img, _ = ridge(img, rng, 200, 6, 200, floor, 4)
    cool = lambda c: tone(c, "090a16", "a0a8dc", 0.8) * 1.15
    img = stand(img, [("rampart", x, 206, {"scale": 1.6, "flip": i % 2 == 1}) for i, x in enumerate(range(30, 1290, 128))], look=lambda c: cool(c) * .55, shadow=.2)
    img = stand(img, [("gate_arch", 640, 214, {"scale": 1.0})], look=lambda c: tone(c, "090a16", "b4bcf0") * 1.3, shadow=.3)
    img = glow(img, 640, 110, 190, "7a5cff", .9, 1.1)
    # Ritual circle, drawn in the floor's perspective.
    ring = np.zeros((H // 2, W // 2), np.uint8)
    c = (320, 202)
    for r, t in [(150, 2), (138, 1), (92, 1), (40, 1)]:
        cv2.ellipse(ring, c, (r, int(r * .52)), 0, 0, 360, 255, t)
    pts = [(int(c[0] + 138 * np.cos(a)), int(c[1] + 138 * .52 * np.sin(a))) for a in np.arange(6) * np.pi / 3 + np.pi / 6]
    for i in range(6):
        cv2.line(ring, pts[i], pts[(i + 2) % 6], 255, 1)
        cv2.circle(ring, pts[i], 5, 255, 1)
    for a in np.arange(36) * np.pi / 18:
        p = [(int(c[0] + r * np.cos(a)), int(c[1] + r * .52 * np.sin(a))) for r in (141, 146)]
        cv2.line(ring, p[0], p[1], 255, 1)
    ring = cv2.resize(ring, (W, H), interpolation=cv2.INTER_NEAREST).astype(np.float32) / 255
    worn = ring * (noise(rng, 26, 3) > .30)
    img = img + rgb("5a48e8") * (cv2.GaussianBlur(ring, (0, 0), 9) * .9)[..., None]
    img = lay(img, np.full_like(img, rgb("a79cff")), worn * .72)
    fire = {"look": lambda k: tone(k, "2a1a90", "e8e2ff", .9) * 1.3, "shadow": 0}
    props = [("pillar_a", 330, 262, {"scale": .95}), ("pillar_b", 950, 262, {"scale": .95}), ("pillar_a", 175, 380, {"scale": 1.15}), ("pillar_b", 1105, 380, {"scale": 1.15}),
             ("column", 45, 560, {"scale": 1.1}), ("column", 1235, 560, {"scale": 1.1, "flip": True}), ("pillar_a", 190, 688, {"scale": 1.25}), ("pillar_b", 1090, 688, {"scale": 1.25}),
             ("rock_mid", 70, 716), ("rock_low", 1215, 716), ("stone_a", 290, 700), ("stone_c", 985, 702), ("stone_b", 445, 244), ("stone_a", 845, 246)]
    img = stand(img, props, look=cool)
    for x, y in [(330, 92), (950, 92), (172, 175), (1108, 175), (186, 464), (1094, 464)]:
        img = put(img, "torch", x, y, 1.0, **fire)
        img = glow(img, x, y - 20, 150, "6a58ff", .55)
    return light(glow(img, 640, 400, 480, "5a50d0", .22, .6), 0.6, colour="04040c")


def ancient_battlefield():
    rng = np.random.default_rng(73)
    img = sky([(0, "4a4540"), (0.4, "7d6f60"), (0.7, "b09a7c"), (1, "ddcba4")], x0=500, y0=100, contrast=.9)
    earth = tone(quilt(DIRT(), rng), "1c130d", "e0c49a", 0.45) * 0.98
    for base, col in [(150, "8d7b68"), (180, "6d5c4c")]:
        img, _ = ridge(img, rng, base, 50, 130, np.full_like(img, rgb(col)), 8)
    img = stand(img, [("banner_b", x, 196, {"scale": s}) for x, s in [(250, .55), (430, .6), (820, .5), (1000, .6)]], fade=.5, fade_to="7d6b58", shadow=0)
    img, crest = ridge(img, rng, 212, 18, 150, earth, 4)
    dry = tone(quilt(GRASS(), rng), "1e1a10", "c2ab62", 0.8) * 0.9
    img = lay(img, dry, scatter(rng, noise(rng, 120) - 0.60, .13) & (YY >= crest[None]))
    for cx, cy, rx, ry in [(430, 330, 82, 26), (850, 450, 105, 32), (560, 560, 90, 26), (1010, 300, 70, 20)]:  # Old craters.
        b = blob(rng, cx, cy, rx, ry, .28, 40)
        img = lay(img, img * np.clip(1 + b * .55, .66, 1)[..., None], b < 0)
        img = lay(img, img * 1.14, scatter(rng, .18 - np.abs(b - .1), .12) & (YY > cy))
    dusty = lambda c: tone(c, "1a130e", "dcc6a0", 0.72) * 1.0
    wood = lambda c: tone(c, "17100b", "b08a60", 0.6)
    bark = lambda c: tone(c, "1a120d", "5a4634")
    weapons = [(x, y, k, a) for x, y, k, a in [(330, 262, 0, 12), (365, 268, 1, -16), (900, 258, 2, 10), (860, 264, 0, -14), (215, 400, 1, 8), (1110, 395, 0, -10), (1150, 408, 2, 15), (245, 560, 2, -12), (985, 640, 1, 14), (420, 690, 0, 18), (835, 696, 2, -16), (890, 702, 1, 8)]]
    img = stand(img, [
        ("dead_tree", 110, 300, {"scale": 1.7, "look": bark}), ("dead_tree", 1190, 292, {"scale": 1.5, "flip": True, "look": bark}),
        ("banner_b", 270, 262, {"scale": 1.15}), ("banner_b", 960, 262, {"scale": 1.1}), ("rock_mid", 470, 240, {"scale": .7}), ("stone_c", 790, 240),
        ("tomb_a", 165, 380, {"scale": 1.2}), ("tomb_c", 120, 400, {"scale": 1.2}), ("crate", 1195, 420, {"look": wood}), ("log_a", 90, 500, {"look": wood}), ("banner_b", 1235, 540, {"scale": 1.5}),
        ("rock_side", 40, 620), ("banner_b", 95, 700, {"scale": 1.7}), ("rock_low", 215, 716), ("tomb_b", 320, 704, {"scale": 1.3}), ("log_c", 1120, 716, {"look": wood, "scale": .95}), ("rock_wide", 1250, 722),
    ], look=dusty)
    for x, y, k, a in weapons:
        img = _weapon(img, x, y, k, a)
    img = fog(img, rng, "cbb28a", .32, 120, 300)
    return light(img, 0.5, colour="1a120c")


def _weapon(img, x, y, kind, lean):
    """A sword, spear or round shield left standing in the earth."""
    s = np.zeros((70, 40, 4), np.uint8)
    def bar(x0, y0, x1, y1, c):
        s[y0:y1, x0:x1] = (*[int(v) for v in rgb(c)], 255)
    if kind == 0:
        bar(18, 22, 23, 68, "2b2826"); bar(19, 23, 21, 68, "b9b4a8"); bar(21, 23, 22, 68, "77736c")
        bar(12, 19, 29, 23, "2b2018"); bar(13, 20, 28, 22, "a37b3c"); bar(18, 8, 23, 19, "2b1b12"); bar(19, 9, 22, 19, "6b4426"); bar(18, 5, 23, 9, "a37b3c")
    elif kind == 1:
        bar(18, 14, 22, 68, "23170f"); bar(19, 14, 21, 68, "7d5633")
        for i in range(14):
            h = min(i // 2, 4) if i < 9 else max(0, (14 - i) - 1)
            bar(20 - h - 1, i, 20 + h + 1, i + 1, "2b2826"); bar(20 - h, i, 20 + h, i + 1, "b9b4a8")
    else:
        cv2.ellipse(s, (20, 50), (17, 18), 0, 0, 360, (*[int(v) for v in rgb("241a12")], 255), -1)
        cv2.ellipse(s, (20, 50), (15, 16), 0, 0, 360, (*[int(v) for v in rgb("6b4a30")], 255), -1)
        for px in (10, 15, 20, 25, 30):
            cv2.line(s, (px, 36), (px, 64), (*[int(v) for v in rgb("4a3120")], 255), 1)
        s[cv2.ellipse(np.zeros((70, 40), np.uint8), (20, 50), (17, 18), 0, 0, 360, 1, -1) == 0] = 0
        cv2.ellipse(s, (20, 50), (15, 16), 0, 0, 360, (*[int(v) for v in rgb("77736a")], 255), 1)
        cv2.circle(s, (20, 50), 4, (*[int(v) for v in rgb("a8a290")], 255), -1)
    s = cv2.warpAffine(s, cv2.getRotationMatrix2D((20, 68), lean, 1), (40, 70), flags=cv2.INTER_NEAREST)
    img = img * (1 - .4 * np.clip(1.2 - ((XX - x - 4) / 20) ** 2 - ((YY - y) / 6) ** 2, 0, 1))[..., None]
    a = s[:62, :, 3] / 255.0  # The point is under the earth.
    y0, x0 = y - 62, x - 20
    img[y0:y, x0:x0 + 40] = lay(img[y0:y, x0:x0 + 40], s[:62, :, :3].astype(np.float32), a)
    return img


def storm_ridge():
    rng = np.random.default_rng(85)
    img = sky([(0, "141b28"), (0.4, "2c394c"), (0.7, "566780"), (1, "a9b9cc")], x0=800, height=300, contrast=1.1)
    bolt = np.zeros((H // 2, W // 2), np.uint8)
    for x, seed in [(150, 3), (478, 9)]:
        r2, p, d = np.random.default_rng(seed), np.array([x, 0.0]), 0.0
        for i in range(22):
            q = p + (r2.normal(0, 5), 5)
            cv2.line(bolt, tuple(int(v) for v in p), tuple(int(v) for v in q), 255, 2 if i < 9 else 1)
            if i in (6, 11):
                t = q.copy()
                for _ in range(7):
                    u = t + (r2.normal(4 if i == 6 else -4, 3), 4)
                    cv2.line(bolt, tuple(int(v) for v in t), tuple(int(v) for v in u), 200, 1)
                    t = u
            p = q
    bolt = cv2.resize(bolt, (W, H), interpolation=cv2.INTER_NEAREST).astype(np.float32) / 255
    img = img + rgb("7fa8ff") * (cv2.GaussianBlur(bolt, (0, 0), 16) * 1.6)[..., None]
    img = lay(img, np.full_like(img, rgb("f2f7ff")), bolt)
    rock = tone(quilt(CRYPT(), rng), "10151d", "b9c6d8", 0.88) * 1.22
    for base, rise, col, k in [(185, 110, "3d4b60", .75), (205, 70, "29343f", .6)]:
        img, top = ridge(img, rng, base, rise, 95, rock * (1 - k) + rgb(col) * k, 10)
        img = lay(img, img * 1.35, (YY - top[None] < 6) & (YY >= top[None]) & (YY < 215))
    # A plateau with a broken rim. Past the rim there is only cloud.
    clouds = sky([(0, "1a2331"), (0.5, "3a4a5f"), (1, "8797ab")], x0=400, height=540)
    drop = clouds.copy()
    drop[180:] = clouds[:540]
    img = lay(img, drop, np.clip((YY - 176) / 60, 0, 1))
    edge = _one_piece(blob(rng, 640, 415, 565, 232, .20, 110))
    lip = np.zeros((H, W), np.float32)
    for i in range(1, 46):  # The cliff face hangs below the rim.
        sh = np.full((H, W), 9.0, np.float32)
        sh[i:] = edge[:-i]
        lip = np.maximum(lip, (sh < 0) * (1 - i / 60))
    streak = cv2.resize(rng.random((H // 24, W // 6)).astype(np.float32), (W, H), interpolation=cv2.INTER_NEAREST)
    face = rock * .42 * (0.7 + .6 * streak)[..., None] * np.maximum(lip, .2)[..., None]
    img = lay(img, face, lip > 0)
    img = lay(img, rock, edge < 0)
    img = lay(img, img * 1.35, (edge < 0) & (edge > -.035))
    img = lay(img, tone(quilt(GRASS(), rng), "12171a", "93a092", .9) * .9, scatter(rng, noise(rng, 100) - .68, .12) & (edge < -.05))
    c = cracks(rng, (640, 420), (480, 180), 92, .46)
    img = lay(img, img * .4, c * (edge < -.03))
    grey = lambda k: tone(k, "0f141b", "aab8c8", .85) * .95
    bark = lambda k: tone(k, "0e1218", "39434f")
    img = stand(img, [
        ("rock_big", 300, 262, {"scale": .9}), ("stone_a", 385, 262), ("rock_group", 960, 262, {"scale": .85}), ("stone_c", 865, 250),
        ("dead_tree", 215, 325, {"scale": 1.25, "look": bark}), ("rock_side", 150, 380, {"scale": 1.1}), ("rock_wide", 1130, 372, {"scale": 1.0}),
        ("rock_tall", 125, 490), ("stone_b", 205, 486), ("rock_side", 1150, 474),
        ("rock_mid", 268, 556), ("stone_c", 385, 606), ("rock_low", 1018, 572, {"scale": .9}), ("stone_b", 940, 602), ("dead_tree", 1092, 524, {"scale": 1.1, "flip": True, "look": bark}),
    ], look=grey, land=edge < 0)
    rain = np.zeros((H, W), np.float32)
    for _ in range(420):
        x, y, n = rng.integers(0, W), rng.integers(0, H - 24), rng.integers(8, 20)
        cv2.line(rain, (int(x), int(y)), (int(x - n // 4), int(y + n)), 1.0, 1)
    img = lay(img, np.full_like(img, rgb("b8c8dc")), rain * .28)
    img = fog(img, rng, "8ea0b6", .35, 150, 300)
    return light(img, 0.5, colour="0a0e16")


def doom_void():
    rng = np.random.default_rng(97)
    base = noise(rng, 330, 5)
    img = np.dstack([np.interp(base, [0, .45, .7, 1], [rgb(k)[c] for k in ("050208", "10061a", "3a0f2c", "8a2430")]) for c in range(3)]).astype(np.float32)
    stars = rng.random((H // 2, W // 2))
    for lim, col in [(.9985, "8d7a9a"), (.9996, "ffe2cc")]:
        img = lay(img, np.full_like(img, rgb(col)), cv2.resize((stars > lim).astype(np.float32), (W, H), interpolation=cv2.INTER_NEAREST))
    # A dead sun behind the island.
    d = np.hypot(XX - 640, YY - 118)
    img = img + rgb("ff5a30") * (np.clip(1 - np.abs(d - 84) / 120, 0, 1) ** 3 * .9)[..., None]
    img = lay(img, np.full_like(img, rgb("ffb070")), (np.abs((d // 2) * 2 - 84) < 3))
    img = lay(img, np.full_like(img, rgb("060208")), d < 82)
    rock = tone(quilt(CRYPT(), rng), "0a0508", "cba6a2", .85) * 1.08
    edge = _one_piece(blob(rng, 640, 420, 540, 224, .24, 100))
    lip = np.zeros((H, W), np.float32)
    for i in range(1, 84):  # Underside of the floating rock.
        sh = np.full((H, W), 9.0, np.float32)
        sh[i:] = edge[:-i]
        lip = np.maximum(lip, (sh + i * .0035 < 0) * (1 - i / 96))
    streak = cv2.resize(rng.random((H // 30, W // 8)).astype(np.float32), (W, H), interpolation=cv2.INTER_NEAREST)
    img = lay(img, (rock * .32 + rgb("2a0c12") * .5) * (0.6 + .7 * streak)[..., None] * np.maximum(lip, .15)[..., None], lip > 0)
    img = lay(img, rock, edge < 0)
    img = lay(img, rgb("ff7a48") * .55 + img * .6, (edge < 0) & (edge > -.022))
    c = cracks(rng, (640, 420), (560, 215), 84, .56) * (edge < -.02)
    img = img + rgb("ff3a18") * (cv2.GaussianBlur(c, (0, 0), 8) * 1.0)[..., None]
    img = lay(img, np.full_like(img, rgb("f0793a")), c * .75)
    dark = lambda k: tone(k, "0a0508", "b08f88", .88) * .95
    for x, y, rx, ry in [(95, 250, 62, 15), (1190, 235, 74, 17), (60, 470, 46, 13), (1235, 480, 52, 14), (190, 650, 60, 14), (1120, 668, 66, 15)]:  # Drifting pieces.
        b = _one_piece(blob(rng, x, y, rx, ry, .3, 40))
        under = ((XX - x) / rx) ** 2 + ((YY - y - ry) / (ry * 2.6)) ** 2 - 1 + (streak - .5) * .7
        img = lay(img, rock * .28, (_one_piece(under) < 0) & (YY > y))
        img = lay(img, rock * .85, b < 0)
    img = stand(img, [
        ("pillar_c", 90, 250, {"scale": .8}), ("rock_mid", 1195, 236, {"scale": .8}), ("tomb_a", 1232, 480), ("stone_a", 62, 468), ("stone_c", 1120, 664), ("rock_tall", 190, 648, {"scale": .6}),
        ("pillar_a", 300, 300, {"scale": .95}), ("pillar_b", 985, 300, {"scale": .95}), ("rock_mid", 410, 256, {"scale": .7}), ("stone_a", 880, 256),
        ("rock_side", 165, 440), ("stone_b", 235, 446), ("pillar_c", 1115, 440), ("rock_tall", 1060, 440, {"scale": .6}),
        ("pillar_a", 290, 628, {"scale": .8}), ("rock_mid", 390, 636, {"scale": .8}), ("rock_low", 960, 634), ("stone_c", 870, 642),
    ], look=dark)
    img = glow(img, 640, 330, 560, "ff5028", .16, .55)
    return light(img, 0.35, colour="040206")


SCENES = [blue_meadow, twilight_ruins, cursed_marsh, abyss_border, abyss_shrine, ancient_battlefield, storm_ridge, doom_void]

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for scene in SCENES:
        if len(sys.argv) < 2 or scene.__name__ in sys.argv[1:]:
            cv2.imwrite(str(OUT / f"{scene.__name__}.png"), np.clip(scene(), 0, 255).astype(np.uint8))
            print(scene.__name__, flush=True)
