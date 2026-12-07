#!/usr/bin/env python3
"""Finalize a generated item icon: black-key remove, trim, pad to 256 RGBA."""
from __future__ import annotations
import argparse
from pathlib import Path
import numpy as np
from PIL import Image

def remove_dark_bg(cell: Image.Image, thresh: int = 24) -> Image.Image:
    arr = np.array(cell.convert("RGBA"))
    rgb = arr[..., :3].astype(np.int16)
    near_black = (rgb[:, :, 0] <= thresh) & (rgb[:, :, 1] <= thresh) & (rgb[:, :, 2] <= thresh)
    # also treat near-pure dark navy as bg
    near_navy = (rgb[:, :, 0] <= 20) & (rgb[:, :, 1] <= 20) & (rgb[:, :, 2] <= 35) & (arr[..., 3] > 0)
    out = arr.copy()
    out[..., 3] = np.where(near_black | near_navy, 0, arr[..., 3]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")

def trim_and_pad(cell: Image.Image, size: int = 256, pad_ratio: float = 0.08) -> Image.Image:
    bbox = cell.split()[-1].getbbox()
    if not bbox:
        return Image.new("RGBA", (size, size), (0, 0, 0, 0))
    cropped = cell.crop(bbox)
    cw, ch = cropped.size
    side = max(cw, ch)
    pad = int(side * pad_ratio)
    canvas = Image.new("RGBA", (side + pad * 2, side + pad * 2), (0, 0, 0, 0))
    canvas.paste(cropped, ((canvas.size[0] - cw) // 2, (canvas.size[1] - ch) // 2), cropped)
    return canvas.resize((size, size), Image.Resampling.LANCZOS)

def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--thresh", type=int, default=24)
    args = ap.parse_args()
    im = Image.open(args.src)
    out = trim_and_pad(remove_dark_bg(im, args.thresh), 256)
    Path(args.dst).parent.mkdir(parents=True, exist_ok=True)
    out.save(args.dst)
    print("wrote", args.dst, out.size)

if __name__ == "__main__":
    main()
