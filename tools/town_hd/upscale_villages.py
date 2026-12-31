#!/usr/bin/env python3
"""Redraw the 1280x720 village plates as 2560x1440 illustrations.

Usage: upscale_villages.py WEIGHTS [village ...]
WEIGHTS is RealESRGAN_x4plus_anime_6B.pth (BSD-3-Clause) from
https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.2.4/RealESRGAN_x4plus_anime_6B.pth
Needs: pip install torch pillow numpy opencv-python-headless. About two minutes per village on a CPU.
"""

import sys
from pathlib import Path

import cv2
import numpy as np
import torch
import torch.nn.functional as F
from PIL import Image
from torch import nn

VILLAGES = Path(__file__).resolve().parents[2] / "assets/backgrounds/villages"
# Dim plates lose trees and walls to black, so they are redrawn brightened and with more detail.
DIM = {"abyssgate", "deadcrown", "demonfall", "mistfall", "moonshadow"}


class RDB(nn.Module):
    def __init__(s, n=64, g=32):
        super().__init__()
        for i in range(5):
            setattr(s, f"conv{i+1}", nn.Conv2d(n + i * g, g if i < 4 else n, 3, 1, 1))

    def forward(s, x):
        fs = [x]
        for i in range(5):
            y = getattr(s, f"conv{i+1}")(torch.cat(fs, 1))
            if i < 4:
                fs.append(F.leaky_relu(y, 0.2))
        return y * 0.2 + x


class RRDB(nn.Module):
    def __init__(s):
        super().__init__()
        s.rdb1, s.rdb2, s.rdb3 = RDB(), RDB(), RDB()

    def forward(s, x):
        return s.rdb3(s.rdb2(s.rdb1(x))) * 0.2 + x


class Net(nn.Module):
    def __init__(s, nb=6):
        super().__init__()
        c = lambda a, b: nn.Conv2d(a, b, 3, 1, 1)
        s.conv_first = c(3, 64)
        s.body = nn.Sequential(*[RRDB() for _ in range(nb)])
        s.conv_body = c(64, 64)
        s.conv_up1, s.conv_up2, s.conv_hr, s.conv_last = (
            c(64, 64),
            c(64, 64),
            c(64, 64),
            c(64, 3),
        )

    def forward(s, x):
        f = s.conv_first(x)
        f = f + s.conv_body(s.body(f))
        l = lambda t: F.leaky_relu(t, 0.2)
        f = l(s.conv_up1(F.interpolate(f, scale_factor=2)))
        f = l(s.conv_up2(F.interpolate(f, scale_factor=2)))
        return s.conv_last(l(s.conv_hr(f)))


@torch.inference_mode()
def up(m, im, tile=160, pad=12):
    a = np.asarray(im.convert("RGB"), np.float32) / 255
    H, W = a.shape[:2]
    out = np.zeros((H * 4, W * 4, 3), np.float32)
    x = torch.from_numpy(np.pad(a, ((pad, pad), (pad, pad), (0, 0)), "reflect")).permute(2, 0, 1)[None]
    for y in range(0, H, tile):
        for z in range(0, W, tile):
            h, w = min(tile, H - y), min(tile, W - z)
            o = m(x[:, :, y : y + h + 2 * pad, z : z + w + 2 * pad])[0].permute(1, 2, 0).numpy()
            out[y * 4 : (y + h) * 4, z * 4 : (z + w) * 4] = o[pad * 4 : (pad + h) * 4, pad * 4 : (pad + w) * 4]
    return Image.fromarray((out.clip(0, 1) * 255 + 0.5).astype(np.uint8))


def redraw(net, src):
    # Shrinking first removes the pixel steps, so the redrawn outlines come out smooth.
    small = src.resize((960, 540), Image.LANCZOS)
    return up(net, small).resize((2560, 1440), Image.LANCZOS)


def redraw_dim(net, src):
    flat = np.asarray(src, np.float32) / 255
    gamma = min(1.0, np.log(0.36) / np.log(flat.mean()))
    bright = Image.fromarray((flat**gamma * 255 + 0.5).astype(np.uint8))
    big = up(net, bright.resize((1088, 612), Image.LANCZOS)).resize((2560, 1440), Image.LANCZOS)
    out = (np.asarray(big, np.float32) / 255) ** (1 / gamma)
    # Take tone and soft texture from the original, and only the edges from the redraw.
    ref = cv2.resize(flat, (2560, 1440), interpolation=cv2.INTER_CUBIC)
    out += cv2.GaussianBlur(ref, (0, 0), 3) - cv2.GaussianBlur(out, (0, 0), 3)
    return Image.fromarray((out.clip(0, 1) * 255 + 0.5).astype(np.uint8))


def main():
    net = Net()
    data = torch.load(sys.argv[1], map_location="cpu", weights_only=True)
    net.load_state_dict(data["params_ema"])
    net.eval()
    for name in sys.argv[2:] or sorted(p.stem for p in VILLAGES.glob("*.png")):
        src = Image.open(VILLAGES / f"{name}.png").convert("RGB")
        big = (redraw_dim if name in DIM else redraw)(net, src)
        big.save(VILLAGES / f"{name}.webp", quality=93, method=6)
        print(name, flush=True)


if __name__ == "__main__":
    main()
