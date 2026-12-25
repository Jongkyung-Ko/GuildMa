#!/usr/bin/env python3
"""Slice generated boss animation strips into 512 RGBA frames."""
from __future__ import annotations

import os
from collections import deque

import numpy as np
from PIL import Image

ROOT = "/agent/repos/GuildMa/assets/sprites/monsters/bosses"
ART = "/opt/cursor/artifacts/assets"
DRY = os.environ.get("BOSS_ANIM_DRY", "")

STRIPS = {
    "malkav": {
        "attack": "malkav_attack.jpg",
        "hit": "malkav_hit_v2.jpg",
        "death": "malkav_death.jpg",
    },
    "malachi": {
        "attack": "malachi_attack_gray.jpg",
        "hit": "malachi_hit_gray.jpg",
        "death": "malachi_death_gray2.jpg",
    },
    "gorgon": {
        "attack": "gorgon_attack_v2.jpg",
        "hit": "gorgon_hit_v2.jpg",
        "death": "gorgon_death.jpg",
    },
    "lilith": {
        "attack": "lilith_attack.jpg",
        "hit": "lilith_hit.jpg",
        "death": "lilith_death.jpg",
    },
    "behemoth": {
        "attack": "behemoth_attack_v2.jpg",
        "hit": "behemoth_hit_v4.jpg",
        "death": "behemoth_death.jpg",
    },
    "vorak": {
        "attack": "vorak_attack.jpg",
        "hit": "vorak_hit_v3.jpg",
        "death": "vorak_death_v2.jpg",
    },
    "morgana": {
        "attack": "morgana_attack_r.jpg",
        "hit": "morgana_hit_v2.jpg",
        "death": "morgana_death.jpg",
    },
    "bone_golem": {
        "hit": "bone_golem_hit.jpg",
        "death": "bone_golem_death.jpg",
    },
    "demon_king": {
        "hit": "demon_king_hit_v3.jpg",
        "death": "demon_king_death.jpg",
    },
}


def _flood(cand: np.ndarray) -> np.ndarray:
    h, w = cand.shape
    bgmask = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        if cand[0, x]:
            bgmask[0, x] = True
            q.append((0, x))
        if cand[h - 1, x]:
            bgmask[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if cand[y, 0] and not bgmask[y, 0]:
            bgmask[y, 0] = True
            q.append((y, 0))
        if cand[y, w - 1] and not bgmask[y, w - 1]:
            bgmask[y, w - 1] = True
            q.append((y, w - 1))
    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < h and 0 <= nx < w and not bgmask[ny, nx] and cand[ny, nx]:
                bgmask[ny, nx] = True
                q.append((ny, nx))
    return bgmask


def _expand_from(seed: np.ndarray, cand: np.ndarray) -> np.ndarray:
    h, w = cand.shape
    mask = seed.copy()
    q: deque[tuple[int, int]] = deque()
    ys, xs = np.where(seed)
    for y, x in zip(ys.tolist(), xs.tolist()):
        q.append((y, x))
    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < h and 0 <= nx < w and not mask[ny, nx] and cand[ny, nx]:
                mask[ny, nx] = True
                q.append((ny, nx))
    return mask


def key_green(im: Image.Image, boss: str) -> Image.Image:
    rgb = np.asarray(im.convert("RGB")).astype(np.int16)
    h, w, _ = rgb.shape
    border = np.concatenate([rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]], axis=0)
    bg = np.median(border, axis=0)
    dist = np.sqrt(((rgb - bg) ** 2).sum(axis=2))
    r = rgb[:, :, 0]
    g = rgb[:, :, 1]
    b = rgb[:, :, 2]
    bgmask = _flood(dist < 62)
    interior = (dist < 86) & (g >= 180) & (r <= 95) & (b <= 95) & ((g - r) >= 90)
    bgmask |= interior
    for _ in range(6):
        touch = np.zeros_like(bgmask)
        touch[1:] |= bgmask[:-1]
        touch[:-1] |= bgmask[1:]
        touch[:, 1:] |= bgmask[:, :-1]
        touch[:, :-1] |= bgmask[:, 1:]
        fringe = touch & (~bgmask) & (dist < 108) & (g >= 175) & (r <= 78) & (b <= 90) & ((g - r) >= 80)
        if not fringe.any():
            break
        bgmask |= fringe
    if boss == "behemoth":
        # Dark contact shadows are green-tinted but far from the bright chroma key.
        shadow = (g > r + 14) & (g > b + 14) & (g > 40) & (r < 140)
        bgmask = _expand_from(bgmask, bgmask | shadow)
    alpha = np.where(bgmask, 0, 255).astype(np.uint8)
    touch = np.zeros_like(bgmask)
    touch[1:] |= bgmask[:-1]
    touch[:-1] |= bgmask[1:]
    touch[:, 1:] |= bgmask[:, :-1]
    touch[:, :-1] |= bgmask[:, 1:]
    edge = (~bgmask) & touch
    spill = edge & (g > r + 18) & (g > b + 18) & (g >= 90)
    out = rgb.copy()
    if spill.any():
        cap = np.maximum(r, b) + 12
        out[:, :, 1] = np.where(spill, np.minimum(g, cap), g)
        fade = spill & (dist < 120) & (r <= 90)
        alpha = np.where(fade, np.minimum(alpha, 90), alpha)
        alpha = np.where(fade & (dist < 100) & (r <= 70), 0, alpha)
    if boss == "morgana":
        # JPEG chroma bleeds green into pale cyan hair. Pull those pixels back toward cyan.
        opaque = alpha > 16
        contam = opaque & (out[:, :, 1] > out[:, :, 2] + 6) & (out[:, :, 1] > out[:, :, 0] + 4)
        if contam.any():
            g2 = out[:, :, 1]
            b2 = out[:, :, 2]
            out[:, :, 1] = np.where(contam, np.minimum(g2, b2 + 4), g2)
            out[:, :, 2] = np.where(contam, np.maximum(b2, np.minimum(g2, b2 + 10)), b2)
        # Soften remaining green rim on wispy hair.
        hair_edge = edge & (out[:, :, 1] > out[:, :, 0] + 8) & (out[:, :, 1] >= 120)
        alpha = np.where(hair_edge & (dist < 130), np.minimum(alpha, 140), alpha)
    rgba = np.dstack([np.clip(out, 0, 255).astype(np.uint8), alpha])
    return Image.fromarray(rgba, "RGBA")


def _dilate(mask: np.ndarray, steps: int) -> np.ndarray:
    out = mask.copy()
    for _ in range(steps):
        nxt = out.copy()
        nxt[1:] |= out[:-1]
        nxt[:-1] |= out[1:]
        nxt[:, 1:] |= out[:, :-1]
        nxt[:, :-1] |= out[:, 1:]
        out = nxt
    return out


def scrub_green_halo(im: Image.Image) -> Image.Image:
    """Remove dark chroma fringe left on the silhouette after JPEG keying.

    Only pixels within a few px of transparency are eligible, and only when
    green dominates while red and blue stay low. Olive scales, cyan magic,
    and interior gems stay.
    """
    arr = np.array(im.convert("RGBA"))
    rgb = arr[:, :, :3].astype(np.int16)
    alpha = arr[:, :, 3]
    r = rgb[:, :, 0]
    g = rgb[:, :, 1]
    b = rgb[:, :, 2]
    bg = alpha <= 16
    near = _dilate(bg, 3)
    halo = (
        near
        & (~bg)
        & (g > r + 12)
        & (g > b + 12)
        & (r <= 96)
        & (b <= 88)
    )
    if halo.any():
        alpha = np.where(halo, 0, alpha)
        rgb = rgb.copy()
        rgb[halo] = 0
        r = rgb[:, :, 0]
        g = rgb[:, :, 1]
        b = rgb[:, :, 2]
        bg = alpha <= 16
    near2 = _dilate(bg, 2)
    spill = (alpha > 16) & near2 & (g > r + 8) & (g > b + 8)
    if spill.any():
        cap = np.maximum(r, b) + 4
        g2 = np.where(spill, np.minimum(g, cap), g)
        rgb = rgb.copy()
        rgb[:, :, 1] = g2
        # Soft leftover rim: fade rather than leave a dark green outline.
        fade = spill & (alpha < 210) & (r <= 80) & (b <= 80)
        alpha = np.where(fade, np.minimum(alpha, 40), alpha)
        kill = fade & (alpha <= 48) & (g > r + 10)
        alpha = np.where(kill, 0, alpha)
    rgb = np.where(alpha[..., None] == 0, 0, rgb)
    out = np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), alpha.astype(np.uint8)])
    return Image.fromarray(out, "RGBA")


def _occupancy_runs(alpha: np.ndarray) -> list[tuple[int, int]]:
    col = (alpha > 16).sum(axis=0)
    occupied = col > 2
    runs: list[tuple[int, int]] = []
    start = None
    gap = 0
    for x, on in enumerate(occupied):
        if on:
            if start is None:
                start = x
            gap = 0
        elif start is not None:
            gap += 1
            if gap > 8:
                runs.append((start, x - gap))
                start = None
                gap = 0
    if start is not None:
        runs.append((start, len(occupied) - 1))
    while len(runs) > 4:
        gaps = [(runs[i + 1][0] - runs[i][1], i) for i in range(len(runs) - 1)]
        _, i = min(gaps)
        runs[i] = (runs[i][0], runs[i + 1][1])
        del runs[i + 1]
    return runs


def _valley_runs(alpha: np.ndarray) -> list[tuple[int, int]]:
    col = (alpha > 16).sum(axis=0).astype(np.float32)
    k = np.ones(11, dtype=np.float32) / 11.0
    sm = np.convolve(col, k, mode="same")
    occ = np.where(sm > 1)[0]
    if len(occ) < 8:
        w = alpha.shape[1]
        return [(i * w // 4, (i + 1) * w // 4 - 1) for i in range(4)]
    x0, x1 = int(occ[0]), int(occ[-1])
    span = max(1, x1 - x0)
    cuts = []
    for frac in (0.25, 0.5, 0.75):
        center = int(x0 + span * frac)
        lo = max(x0 + 8, center - int(span * 0.12))
        hi = min(x1 - 8, center + int(span * 0.12))
        if hi <= lo:
            cuts.append(center)
        else:
            cuts.append(lo + int(np.argmin(sm[lo : hi + 1])))
    # Keep cuts strictly increasing.
    for i in range(1, 3):
        if cuts[i] <= cuts[i - 1] + 4:
            cuts[i] = cuts[i - 1] + 4
    bounds = [x0, cuts[0], cuts[1], cuts[2], x1]
    return [(bounds[i] if i == 0 else bounds[i] + 1, bounds[i + 1]) for i in range(4)]


def _label(mask: np.ndarray) -> tuple[np.ndarray, int]:
    h, w = mask.shape
    labels = np.zeros((h, w), dtype=np.int32)
    n = 0
    for y in range(h):
        for x in range(w):
            if not mask[y, x] or labels[y, x]:
                continue
            n += 1
            q: deque[tuple[int, int]] = deque([(y, x)])
            labels[y, x] = n
            while q:
                cy, cx = q.popleft()
                for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                    if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and labels[ny, nx] == 0:
                        labels[ny, nx] = n
                        q.append((ny, nx))
    return labels, n


def _drop_cut_debris(crop: Image.Image) -> Image.Image:
    arr = np.array(crop)
    alpha = arr[:, :, 3]
    mask = alpha > 16
    if not mask.any():
        return crop
    labels, n = _label(mask)
    if n <= 1:
        return crop
    h, w = mask.shape
    areas = [(labels == i).sum() for i in range(1, n + 1)]
    main = int(np.argmax(areas)) + 1
    main_area = int(areas[main - 1])
    keep = np.zeros(n + 1, dtype=bool)
    keep[main] = True
    for i in range(1, n + 1):
        if i == main:
            continue
        ys, xs = np.where(labels == i)
        touches_cut = bool((xs <= 1).any() or (xs >= w - 2).any())
        area = int(areas[i - 1])
        # Neighbor slices sit on the cut. Detached sparks/bones stay if they do not touch it.
        if touches_cut and area < max(80, int(main_area * 0.22)):
            continue
        if area < 18:
            continue
        keep[i] = True
    drop = mask & ~keep[labels]
    if drop.any():
        arr[drop] = (0, 0, 0, 0)
    return Image.fromarray(arr, "RGBA")


def split_four(im: Image.Image) -> list[Image.Image]:
    alpha = np.asarray(im.split()[-1])
    runs = _occupancy_runs(alpha)
    if len(runs) != 4:
        runs = _valley_runs(alpha)
    frames = []
    w, h = im.size
    for x0, x1 in runs:
        x0c = max(0, x0)
        x1c = min(w - 1, x1)
        crop = im.crop((x0c, 0, x1c + 1, h))
        crop = _drop_cut_debris(crop)
        bb = crop.split()[-1].getbbox()
        if bb is None:
            frames.append(Image.new("RGBA", (8, 8), (0, 0, 0, 0)))
        else:
            frames.append(crop.crop(bb))
    return frames


def fit_frame(sprite: Image.Image, idle: Image.Image) -> Image.Image:
    idle_bb = idle.split()[-1].getbbox()
    assert idle_bb
    target_h = idle_bb[3] - idle_bb[1]
    target_w = idle_bb[2] - idle_bb[0]
    sw, sh = sprite.size
    scale = min(target_h / max(1, sh), (target_w * 1.15) / max(1, sw), 1.35)
    if sh >= target_h * 0.72:
        scale = target_h / max(1, sh)
        if sw * scale > 500:
            scale = 500 / sw
    nw, nh = max(1, int(round(sw * scale))), max(1, int(round(sh * scale)))
    sprite = sprite.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    x = (512 - nw) // 2
    y = idle_bb[3] - nh
    y = max(4, min(y, 508 - nh))
    x = max(4, min(x, 508 - nw))
    canvas.paste(sprite, (x, y), sprite)
    return canvas


## Bosses whose painted art has no body-green. Malachi and Gorgon keep theirs.
NO_BODY_GREEN = {
    "lilith",
    "malkav",
    "behemoth",
    "vorak",
    "volcano_warden",
    "morgana",
    "bone_golem",
    "demon_king",
}


def _chroma_speck_mask(arr: np.ndarray) -> np.ndarray:
    rgb = arr[:, :, :3].astype(np.int16)
    alpha = arr[:, :, 3]
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    return (alpha > 8) & (g > 108) & (g > r + 26) & (g > b + 20) & (r < 140) & (b < 150)


def scrub_chroma_specks(im: Image.Image, boss: str) -> Image.Image:
    """Remove leftover screen-green blobs that survived the border key.

    Skipped for Malachi and Gorgon, whose bodies are green. Small blobs that
    touch transparency are cleared; enclosed blobs are inpainted from nearby
    body pixels so bone gaps and cloth folds do not keep chroma holes.
    """
    if boss not in NO_BODY_GREEN:
        return im
    arr = np.array(im.convert("RGBA"))
    mask = _chroma_speck_mask(arr)
    if not mask.any():
        return im
    labels, n = _label(mask)
    alpha = arr[:, :, 3]
    rgb = arr[:, :, :3].astype(np.int16)
    h, w = mask.shape
    for i in range(1, n + 1):
        ys, xs = np.where(labels == i)
        if len(xs) == 0 or len(xs) > 500:
            continue
        comp = labels == i
        for y, x in zip(ys.tolist(), xs.tolist()):
            touches_bg = False
            for ny in (y - 1, y, y + 1):
                for nx in (x - 1, x, x + 1):
                    if not (0 <= ny < h and 0 <= nx < w) or alpha[ny, nx] <= 16:
                        touches_bg = True
                        break
                if touches_bg:
                    break
            if touches_bg:
                alpha[y, x] = 0
                rgb[y, x] = 0
                continue
            samples = []
            for rad in range(1, 6):
                for ny in range(y - rad, y + rad + 1):
                    for nx in range(x - rad, x + rad + 1):
                        if (
                            0 <= ny < h
                            and 0 <= nx < w
                            and alpha[ny, nx] > 16
                            and not comp[ny, nx]
                            and not mask[ny, nx]
                        ):
                            samples.append(rgb[ny, nx])
                if samples:
                    break
            if samples:
                rgb[y, x] = np.median(np.stack(samples), axis=0)
            else:
                alpha[y, x] = 0
                rgb[y, x] = 0
    near = mask.copy()
    for _ in range(2):
        nxt = near.copy()
        nxt[1:] |= near[:-1]
        nxt[:-1] |= near[1:]
        nxt[:, 1:] |= near[:, :-1]
        nxt[:, :-1] |= near[:, 1:]
        near = nxt
    spill = (
        (alpha > 16)
        & near
        & (rgb[:, :, 1] > rgb[:, :, 0] + 10)
        & (rgb[:, :, 1] > rgb[:, :, 2] + 10)
        & (rgb[:, :, 0] < 150)
    )
    if spill.any():
        cap = np.maximum(rgb[:, :, 0], rgb[:, :, 2]) + 4
        rgb[:, :, 1] = np.where(spill, np.minimum(rgb[:, :, 1], cap), rgb[:, :, 1])
    rgb = np.where(alpha[..., None] == 0, 0, rgb)
    out = np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), alpha.astype(np.uint8)])
    return Image.fromarray(out, "RGBA")


def leftover_chroma(im: Image.Image) -> int:
    a = np.asarray(im)
    rgb = a[:, :, :3].astype(np.int16)
    mask = (a[:, :, 3] > 16) & (rgb[:, :, 1] > 190) & (rgb[:, :, 0] < 70) & (rgb[:, :, 2] < 70)
    return int(mask.sum())


def save_sheet(frames: list[Image.Image], path: str) -> None:
    sheet = Image.new("RGBA", (512 * 4, 512), (0, 0, 0, 255))
    for i, fr in enumerate(frames):
        sheet.paste(fr, (i * 512, 0), fr)
    sheet.convert("RGB").save(path, quality=90)


def main() -> None:
    missing = []
    out_root = DRY if DRY else ROOT
    os.makedirs(out_root, exist_ok=True)
    leftover_total = 0
    for boss, anims in STRIPS.items():
        idle_path = os.path.join(ROOT, boss, "idle.png")
        idle = Image.open(idle_path).convert("RGBA")
        for anim, fname in anims.items():
            src = os.path.join(ART, fname)
            if not os.path.isfile(src):
                missing.append(src)
                continue
            keyed = key_green(Image.open(src), boss)
            raw_frames = split_four(keyed)
            frames = [
                scrub_chroma_specks(scrub_green_halo(fit_frame(fr, idle)), boss)
                for fr in raw_frames
            ]
            out_dir = os.path.join(out_root, boss, anim) if not DRY else out_root
            os.makedirs(out_dir, exist_ok=True)
            fitted = []
            for i, fr in enumerate(frames):
                leftover = leftover_chroma(fr)
                leftover_total += leftover
                name = f"{anim}_{i:02d}.png" if not DRY else f"{boss}_{anim}_{i:02d}.png"
                dest = os.path.join(out_dir, name)
                fr.save(dest)
                fitted.append(fr)
                if leftover:
                    print(f"  leftover chroma {boss}/{anim}_{i:02d}: {leftover}px")
            if DRY:
                save_sheet(fitted, os.path.join(out_root, f"{boss}_{anim}_sheet.jpg"))
            print(f"{boss}/{anim}: {len(frames)} frames from {fname}")
    if missing:
        raise SystemExit("missing strips:\n" + "\n".join(missing))
    if DRY:
        print("dry leftover chroma px", leftover_total)
        return
    src = os.path.join(ROOT, "vorak")
    dst = os.path.join(ROOT, "volcano_warden")
    for anim in ("attack", "hit", "death"):
        os.makedirs(os.path.join(dst, anim), exist_ok=True)
        for i in range(4):
            name = f"{anim}_{i:02d}.png"
            Image.open(os.path.join(src, anim, name)).save(os.path.join(dst, anim, name))
    print("copied vorak pack to volcano_warden")
    print("leftover chroma px", leftover_total)


if __name__ == "__main__":
    main()
