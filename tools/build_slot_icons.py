#!/usr/bin/env python3
"""Battle tray pictures: the item art without its black card and margins.

Reads every item usable in battle from data/items.json and writes
assets/items/slots/<icon name>.png. The originals stay as they are.
Run again after adding such an item: python3 tools/build_slot_icons.py
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/items/slots"
USABLE = ("heal", "revive_hp_percent", "heal_mp", "buff_atk", "party_buff", "bomb_damage", "summon_role")


def cut(path: Path) -> Image.Image:
    px = np.asarray(Image.open(path).convert("RGBA")).astype(float) / 255.0
    value = px[..., :3].max(axis=2)
    if px[2, 2, 3] > 0.9 and value[2, 2] < 0.1:
        # Only black joined to the edge is background, so dark parts of the subject stay solid.
        labels, _ = ndimage.label(value <= 0.16)
        edge = set(labels[0]) | set(labels[-1]) | set(labels[:, 0]) | set(labels[:, -1])
        back = np.isin(labels, [n for n in edge if n])
        t = np.clip((value - 0.05) / 0.11, 0, 1)
        px[..., 3] = np.where(back, t * t * (3 - 2 * t), px[..., 3])
    ys, xs = np.where(px[..., 3] > 0.35)
    top, left = max(0, ys.min() - 3), max(0, xs.min() - 3)
    px = px[top : ys.max() + 4, left : xs.max() + 4]
    return Image.fromarray((px * 255 + 0.5).astype("uint8"), "RGBA")


def main() -> None:
    items = json.loads((ROOT / "data/items.json").read_text(encoding="utf-8"))
    items = items.get("items", items) if isinstance(items, dict) else items
    items = items.values() if isinstance(items, dict) else items
    OUT.mkdir(parents=True, exist_ok=True)
    icons = {i["icon"] for i in items if isinstance(i, dict) and any(i.get(k) for k in USABLE)}
    for icon in sorted(icons):
        src = ROOT / icon.removeprefix("res://")
        cut(src).save(OUT / src.name, optimize=True)
        print(src.name)


if __name__ == "__main__":
    main()
