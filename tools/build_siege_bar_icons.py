#!/usr/bin/env python3
"""Cut the bottom bar icons out of the painted siege layout, with a clear background.

    python3 tools/build_siege_bar_icons.py     # writes assets/icons/siege/bar_*.png

Needs Pillow and numpy.
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets/backgrounds/siege/siege_ui_layout_ref.png"
OUT = ROOT / "assets/icons/siege"
BOXES = {
    "reserve": (20, 867, 82, 917),
    "tank": (624, 872, 662, 913),
    "dps": (762, 875, 801, 913),
    "healer": (905, 872, 945, 913),
    "mage": (1043, 875, 1081, 913),
}
SIZE = 64  # canvas side; the icon fills it and is centred


def cut(box) -> Image.Image:
    rgb = np.asarray(Image.open(SOURCE).convert("RGB").crop(box), dtype=float)
    edge = np.concatenate([rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]])
    back = np.median(edge, axis=0)
    alpha = np.clip((np.abs(rgb - back).max(axis=2) - 22) / 60, 0, 1)
    solid = np.where(alpha[..., None] > 0, (rgb - back * (1 - alpha[..., None])) / np.maximum(alpha[..., None], 0.01), 0)
    premul = np.dstack([np.clip(solid, 0, 255) * alpha[..., None], alpha * 255]).astype(np.uint8)
    icon = Image.fromarray(premul, "RGBa").convert("RGBA")
    icon = icon.crop(icon.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox())
    scale = SIZE / max(icon.size)
    icon = icon.convert("RGBa").resize([round(side * scale) for side in icon.size], Image.LANCZOS).convert("RGBA")
    canvas = Image.new("RGBA", (SIZE, SIZE))
    canvas.paste(icon, ((SIZE - icon.width) // 2, (SIZE - icon.height) // 2))
    return canvas


if __name__ == "__main__":
    for name, box in BOXES.items():
        cut(box).save(OUT / f"bar_{name}.png")
