#!/usr/bin/env python3
"""Draw the small sprites of the living village: bird (4 wing frames), snowflake, petal, glint."""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "assets/effects/town"
S = 8  # Drawn large, then shrunk for smooth edges.


def bird_frame(lift):
    """lift: +1 wings up, -1 wings down. The bird faces right in a 96x64 frame."""
    img = Image.new("RGBA", (96 * S, 64 * S))
    d = ImageDraw.Draw(img)
    line, white, shade, dark = (46, 48, 66, 255), (250, 250, 252, 255), (205, 211, 226, 255), (150, 158, 182, 255)

    def poly(points, fill, width=2.2):
        pts = [(x * S, y * S) for x, y in points]
        d.polygon(pts, fill=fill)
        d.line(pts + [pts[0], pts[1]], fill=line, width=int(width * S), joint="curve")

    def wing(x, y, lift, fill, size):
        # Broad at the shoulder, bent at the wrist, long feathers swept back.
        up = -lift
        wrist = (x + 3 * size, y + up * 13 * size)
        tip = (x - 15 * size, y + up * 27 * size)
        trail = (x - 13 * size, y + up * 12 * size)
        poly([(x + 9, y), wrist, tip, trail, (x - 11, y + 2)], fill)

    wing(52, 32, lift * 0.9, dark, 0.92)
    poly([(32, 34), (12, 30), (16, 36), (11, 41), (32, 41)], shade)
    body = [(48 + 21 * math.cos(a), 37 + 7.2 * math.sin(a)) for a in [i * math.tau / 28 for i in range(28)]]
    poly(body, white)
    head = [(69 + 7.5 * math.cos(a), 33.5 + 6.5 * math.sin(a)) for a in [i * math.tau / 20 for i in range(20)]]
    poly(head, white)
    d.ellipse([52 * S, 33 * S, 71 * S, 42 * S], fill=white)
    poly([(75.5, 32), (83, 35), (75.5, 37)], (240, 170, 70, 255), 1.6)
    d.ellipse([70 * S, 30.5 * S, 73 * S, 33.5 * S], fill=line)
    wing(50, 35, lift, shade, 1.0)
    return img.resize((96, 64), Image.LANCZOS)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGBA", (384, 64))
    for i, lift in enumerate((1.15, 0.5, -0.4, -0.95)):
        sheet.paste(bird_frame(lift), (i * 96, 0))
    sheet.save(OUT / "bird.png")

    dot = Image.new("L", (32, 32))
    ImageDraw.Draw(dot).ellipse([7, 7, 24, 24], fill=255)
    white = Image.new("L", (32, 32), 255)
    soft = dot.filter(ImageFilter.GaussianBlur(3.2))
    Image.merge("RGBA", (white, white, white, soft)).save(OUT / "soft_dot.png")

    petal = Image.new("RGBA", (24 * S, 24 * S))
    d = ImageDraw.Draw(petal)
    d.ellipse([3 * S, 7 * S, 21 * S, 17 * S], fill=(255, 176, 214, 255))
    d.ellipse([8 * S, 8 * S, 20 * S, 14 * S], fill=(255, 214, 234, 255))
    d.polygon([(0, 12 * S), (6 * S, 9 * S), (5 * S, 12 * S), (6 * S, 15 * S)], fill=(255, 176, 214, 255))
    petal.resize((24, 24), Image.LANCZOS).save(OUT / "petal.png")

    size = 64
    ray = Image.new("L", (size, size))
    px = ray.load()
    for y in range(size):
        for x in range(size):
            u, v = abs(x - 31.5) / 31.5, abs(y - 31.5) / 31.5
            star = max(0.0, 1 - u) ** 2.2 * max(0.0, 1 - v * 11) + max(0.0, 1 - v) ** 2.2 * max(0.0, 1 - u * 11)
            core = max(0.0, 1 - math.hypot(u, v) * 2.6) ** 2
            px[x, y] = int(255 * min(1.0, star + core))
    w = Image.new("L", (size, size), 255)
    Image.merge("RGBA", (w, w, w, ray)).save(OUT / "glint.png")


if __name__ == "__main__":
    main()
