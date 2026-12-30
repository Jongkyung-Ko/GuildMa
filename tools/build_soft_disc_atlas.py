#!/usr/bin/env python3
"""Bake the siege smoke discs into one atlas (assets/sprites/vfx/dust/soft_discs.png).

The smoke used to stack 8 circles per puff on every frame. Each cell holds that stack for one
puff opacity, normalised so the drawing code only multiplies the final opacity. Cell 7 is solid.
"""
import numpy as np
from PIL import Image

CELL, RADIUS, RINGS = 256, 126.0, 8
LEVELS = [0.10, 0.25, 0.40, 0.55, 0.70, 0.85]

axis = np.arange(CELL) + 0.5 - CELL / 2
r = np.hypot(*np.meshgrid(axis, axis)) / RADIUS
covered = np.clip(RINGS + 1 - np.ceil(r * RINGS), 0, RINGS)
atlas = np.zeros((CELL * 2, CELL * 4), np.float64)
for i, a in enumerate(LEVELS):
    stack = 1 - (1 - a / RINGS) ** covered
    full = 1 - (1 - a / RINGS) ** RINGS
    y, x = divmod(i, 4)
    atlas[y * CELL:(y + 1) * CELL, x * CELL:(x + 1) * CELL] = stack / full
atlas[CELL:, CELL * 3:] = r <= 1.0
out = np.full((*atlas.shape, 4), 255, np.uint8)
out[..., 3] = np.round(atlas * 255)
Image.fromarray(out).save("assets/sprites/vfx/dust/soft_discs.png", optimize=True)
