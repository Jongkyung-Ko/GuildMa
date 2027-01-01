#!/usr/bin/env python3
"""Build elf and orc skill animations from each race's own combat sprites."""
import json
import math
import struct
import subprocess
import zlib
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
W, H = 320, 164
FX, FY = 116, 148
Y, X = np.mgrid[0:H, 0:W].astype(np.float32)

SEQUENCES = {
    "tank": [0, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 0],
    "dps": [0, 0, 4, 4, 5, 5, 6, 6, 7, 7, 1, 0],
    "mage": [0, 2, 2, 3, 3, 4, 4, 5, 6, 6, 1, 0],
    "healer": [0, 3, 3, 4, 4, 5, 5, 6, 6, 6, 1, 0],
    "lord": [0, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 0],
}


def write_png(path, array):
    a = np.asarray(array, dtype=np.uint8)
    h, w = a.shape[:2]

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    raw = b"".join(b"\0" + row.tobytes() for row in a)
    path.write_bytes(
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b"")
    )


def blend(dst, src, x=0, y=0):
    sh, sw = src.shape[:2]
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(W, x + sw), min(H, y + sh)
    if x1 <= x0 or y1 <= y0:
        return
    s = src[y0-y:y1-y, x0-x:x1-x].astype(np.float32) / 255.0
    d = dst[y0:y1, x0:x1].astype(np.float32) / 255.0
    sa, da = s[..., 3:4], d[..., 3:4]
    out = sa + da * (1.0 - sa)
    rgb = (s[..., :3] * sa + d[..., :3] * da * (1.0 - sa)) / np.maximum(out, 1e-6)
    dst[y0:y1, x0:x1] = np.clip(np.concatenate([rgb, out], axis=-1) * 255 + .5, 0, 255).astype(np.uint8)


class Effect:
    def __init__(self, color, fade):
        self.image = np.zeros((H, W, 4), dtype=np.uint8)
        self.color = color
        self.fade = fade

    def mask(self, mask, color=None, alpha=1.0):
        m = np.asarray(mask, dtype=bool)
        if not m.any():
            return
        c = self.color if color is None else color
        a = float(np.clip(alpha * self.fade, 0, 1))
        s = self.image[m].astype(np.float32) / 255.0
        da = s[:, 3:4]
        out = a + da * (1 - a)
        rgb = (np.array(c, dtype=np.float32) / 255.0 * a + s[:, :3] * da * (1 - a)) / np.maximum(out, 1e-6)
        self.image[m] = np.clip(np.concatenate([rgb, out], axis=-1) * 255 + .5, 0, 255).astype(np.uint8)

    def ellipse(self, cx, cy, rx, ry, width=2.0, color=None, alpha=1.0, start=None, end=None):
        rx, ry = max(rx, 1), max(ry, 1)
        r = np.sqrt(((X-cx)/rx)**2 + ((Y-cy)/ry)**2)
        m = np.abs(r-1) * min(rx, ry) <= width / 2
        if start is not None:
            ang = np.arctan2((Y-cy)/ry, (X-cx)/rx)
            m &= (ang >= start) & (ang <= end)
        self.mask(m, color, alpha)

    def disc(self, cx, cy, rx, ry=None, color=None, alpha=1.0):
        ry = rx if ry is None else ry
        self.mask(((X-cx)/max(rx, .5))**2 + ((Y-cy)/max(ry, .5))**2 <= 1, color, alpha)

    def line(self, x1, y1, x2, y2, width=2, color=None, alpha=1.0):
        dx, dy = x2-x1, y2-y1
        t = np.clip(((X-x1)*dx + (Y-y1)*dy) / max(dx*dx+dy*dy, .001), 0, 1)
        self.mask((X-(x1+t*dx))**2 + (Y-(y1+t*dy))**2 <= (width/2)**2, color, alpha)

    def poly(self, points, color=None, alpha=1.0, fill=False, width=2):
        if fill:
            inside = np.zeros((H, W), dtype=bool)
            j = len(points)-1
            for i in range(len(points)):
                xi, yi = points[i]
                xj, yj = points[j]
                cross = ((yi > Y) != (yj > Y)) & (X < (xj-xi)*(Y-yi)/(yj-yi if yj != yi else .0001)+xi)
                inside ^= cross
                j = i
            self.mask(inside, color, alpha)
        else:
            for i in range(len(points)):
                a, b = points[i], points[(i+1) % len(points)]
                self.line(a[0], a[1], b[0], b[1], width, color, alpha)

    def star(self, cx, cy, size, color=None, alpha=1.0):
        dx, dy = np.abs(X-cx), np.abs(Y-cy)
        self.mask((dx/max(size, 1) + dy/max(size*.28, .7) <= 1) | (dy/max(size, 1) + dx/max(size*.28, .7) <= 1), color, alpha)

    def cross(self, cx, cy, size, color=None):
        self.line(cx-size, cy, cx+size, cy, max(2, size*.65), color)
        self.line(cx, cy-size, cx, cy+size, max(2, size*.65), color)

    def slash(self, cx, cy, rx, ry, angle, color=None):
        ca, sa = math.cos(angle), math.sin(angle)
        u = (X-cx)*ca + (Y-cy)*sa
        v = -(X-cx)*sa + (Y-cy)*ca
        outer = (u/rx)**2 + (v/ry)**2
        inner = ((u+rx*.38)/(rx*1.05))**2 + (v/(ry*1.02))**2
        self.mask((outer <= 1) & (inner >= 1), color or self.color, .92)
        inner2 = ((u+rx*.15)/(rx*1.02))**2 + (v/(ry*.96))**2
        self.mask((outer <= .88) & (inner2 >= 1), (255, 250, 225), .95)

    def shield(self, cx, cy, size, color=None):
        pts = [(cx-size*.8, cy-size*.8), (cx, cy-size), (cx+size*.8, cy-size*.8),
               (cx+size*.7, cy+size*.2), (cx, cy+size), (cx-size*.7, cy+size*.2)]
        self.poly(pts, color, .22, fill=True)
        self.poly(pts, color, .95, width=3)
        self.line(cx, cy-size*.6, cx, cy+size*.6, 2, (255, 250, 220))
        self.line(cx-size*.4, cy-size*.15, cx+size*.4, cy-size*.15, 2, (255, 250, 220))

    def orb(self, cx, cy, size, color=None):
        c = self.color if color is None else color
        self.disc(cx, cy, size*1.65, color=c, alpha=.18)
        self.disc(cx, cy, size*1.2, color=c, alpha=.45)
        self.disc(cx, cy, size, color=c, alpha=.95)
        self.disc(cx+1, cy-1, size*.52, color=(255, 252, 230))

    def snow(self, cx, cy, size, color=None):
        for k in range(3):
            a = k*math.pi/3
            dx, dy = math.cos(a)*size, math.sin(a)*size
            self.line(cx-dx, cy-dy, cx+dx, cy+dy, 2, color)


COLORS = {
    "SK_LRD_001": (255, 204, 72),
    "SK_LRD_002": (92, 174, 255),
    "SK_LRD_003": (255, 166, 65),
    "SK_TNK_001": (255, 211, 92),
    "SK_TNK_002": (255, 105, 76),
    "SK_TNK_003": (116, 220, 151),
    "SK_DPS_001": (112, 225, 255),
    "SK_DPS_002": (255, 190, 80),
    "SK_DPS_003": (255, 111, 119),
    "SK_HLR_001": (105, 239, 145),
    "SK_HLR_002": (255, 224, 112),
    "SK_HLR_003": (91, 207, 255),
    "SK_MAG_001": (180, 123, 255),
    "SK_MAG_002": (255, 133, 43),
    "SK_MAG_003": (112, 220, 255),
}


def effects(sid, frame, height, muzzle):
    fade = [0, .35, .55, .75, .9, 1, 1, 1, .9, .7, .4, 0][frame]
    back = Effect(COLORS[sid], fade)
    front = Effect(COLORS[sid], fade)
    if fade <= 0:
        return back, front
    t = (frame-1)/10
    cx, cy = FX, FY-height*.5
    active = 4 <= frame <= 10
    p = min(1, max(0, (frame-4)/6))

    if sid in ["SK_LRD_001", "SK_LRD_002", "SK_TNK_003", "SK_HLR_001", "SK_HLR_002", "SK_HLR_003"]:
        spread = 78 if sid in ["SK_LRD_001", "SK_LRD_002", "SK_HLR_002"] else 43
        back.ellipse(cx, FY-2, spread*(.65+.35*min(1, t*2)), 9, 3)
        back.ellipse(cx, FY-2, spread*.65, 5, 1, (255, 248, 210), .7)
        for k in range(10):
            a = k*2.399
            px = cx + math.cos(a)*spread*(.45+.5*((k % 3)/2))
            py = FY-8-((t*100+k*13) % (height+8))
            layer = front if k % 2 == 0 else back
            if sid in ["SK_HLR_001", "SK_HLR_002"]:
                layer.cross(px, py, 3+(k % 3), None)
            elif sid in ["SK_LRD_001", "SK_LRD_002"]:
                layer.line(px-4, py+3, px, py-2, 2)
                layer.line(px, py-2, px+4, py+3, 2)
            else:
                layer.star(px, py, 3+(k % 3))
        if sid == "SK_HLR_002":
            for offset in [-65, 0, 65]:
                back.mask((np.abs(X-(cx+offset)) < 10) & (Y > 20) & (Y < FY), alpha=.18)
                back.line(cx+offset, 25, cx+offset, FY-3, 2, alpha=.45)
        if sid in ["SK_HLR_003", "SK_TNK_003", "SK_LRD_002"]:
            rx = 65 if sid == "SK_LRD_002" else 43
            ry = height*.57+4
            front.disc(cx, cy, rx, ry, alpha=.10)
            front.ellipse(cx, cy, rx, ry, 2.5)
            front.ellipse(cx, cy, rx-4, ry-4, 1, (230, 255, 255), .45, -2.7, -1.5)
        return back, front

    if sid == "SK_TNK_001":
        if frame >= 2:
            size = 25 + 8*min(1, frame/5)
            front.shield(cx+43, cy+2, size)
        if active:
            for k in range(7):
                a = -1.3+k*.43
                r1, r2 = 12+p*12, 25+p*35
                front.line(cx+65+math.cos(a)*r1, cy+math.sin(a)*r1*.65,
                           cx+65+math.cos(a)*r2, cy+math.sin(a)*r2*.65, 2)
        return back, front

    if sid == "SK_TNK_002":
        back.ellipse(cx, FY-2, 30+t*65, 6+t*8, 2)
        for k in range(3):
            r = 30 + ((t*1.4+k/3) % 1)*65
            front.ellipse(cx, cy-8, r, r*.65, 3, start=-.65, end=.65)
            front.ellipse(cx, cy-8, r, r*.65, 3, start=2.49, end=3.14159)
            front.ellipse(cx, cy-8, r, r*.65, 3, start=-3.14159, end=-2.49)
        return back, front

    if sid.startswith("SK_MAG"):
        mx, my = muzzle
        if frame <= 4:
            front.orb(mx, my, 3+frame*1.5)
            front.ellipse(mx, my, 12+frame, 12+frame, 1, alpha=.7)
        elif frame <= 7:
            q = (frame-4)/3
            px = mx+(cx+112-mx)*q
            py = my+(cy-my)*q
            for k in range(5, 0, -1):
                front.disc(px-k*7, py+math.sin(k+frame)*2, max(2, 9-k*1.4), alpha=.65-k*.08)
            if sid == "SK_MAG_003":
                front.poly([(px-15, py), (px, py-8), (px+17, py), (px, py+8)], fill=True)
                front.line(px-10, py, px+13, py, 2, (240, 255, 255))
            else:
                front.orb(px, py, 11 if sid == "SK_MAG_002" else 8)
        else:
            ex = cx+112
            radius = (12+(frame-7)*12) if sid == "SK_MAG_002" else (8+(frame-7)*6)
            front.ellipse(ex, cy, radius, radius, 3)
            if frame == 8:
                front.orb(ex, cy, 15 if sid == "SK_MAG_002" else 9)
            for k in range(10):
                a = k*math.tau/10
                px, py = ex+math.cos(a)*radius, cy+math.sin(a)*radius
                if sid == "SK_MAG_003":
                    front.snow(px, py, 4)
                elif sid == "SK_MAG_002":
                    front.disc(px, py, 5 if k % 2 else 7, alpha=.8)
                else:
                    front.star(px, py, 5)
            if sid == "SK_MAG_002":
                back.ellipse(ex, FY-2, radius+8, 8, 3)
        return back, front

    # Physical attacks: distinct slashes, thrusts, and forward movement trails.
    if sid in ["SK_DPS_002", "SK_LRD_003"]:
        for k in range(5):
            yy = cy-32+k*15
            end = cx-15+(k % 2)*18
            back.line(end-45-20*math.sin(t*math.pi), yy, end+15, yy, 2, alpha=.8)
    if active:
        if sid == "SK_DPS_001":
            idx = min(2, (frame-4)//2)
            angles = [-.55, 2.5, -.1]
            front.slash(cx+55+(idx % 2)*12, cy+(idx-1)*10, 43, 43, angles[idx])
        elif sid == "SK_DPS_002":
            length = 65+45*min(1, p*2)
            front.poly([(cx+20, cy-5), (cx+20+length, cy), (cx+20, cy+5)], fill=True)
            front.line(cx+25, cy, cx+25+length, cy, 2, (255, 252, 225))
            front.star(cx+30+length, cy, 12)
        elif sid == "SK_DPS_003":
            front.slash(cx+55, cy, 65, 62, -.35)
            front.line(cx+5, cy+43, cx+145, cy-43, 3, (255, 245, 225), .85)
        elif sid == "SK_LRD_003":
            front.slash(cx+53, cy, 55, 50, -.4)
            front.slash(cx+76, cy+4, 38, 36, 2.7, (177, 133, 255))
        for k in range(6):
            a = k*math.tau/6+.3
            r = 15+p*42
            front.star(cx+75+math.cos(a)*r, cy+math.sin(a)*r, 3+(k % 2)*2)
    else:
        front.star(cx+28, cy, 4+frame*1.5)
    return back, front


def clean_body(body, look_id, job):
    from collections import deque

    out = body.copy()
    if job in ["mage", "healer"]:
        # Some source frames contain detached weapon or effect fragments.
        mask = out[..., 3] > 20
        seen = np.zeros(mask.shape, dtype=bool)
        h, w = mask.shape
        largest = []
        for y, x in zip(*np.where(mask)):
            if seen[y, x]:
                continue
            seen[y, x] = True
            queue = deque([(int(y), int(x))])
            component = []
            while queue:
                cy, cx = queue.popleft()
                component.append((cy, cx))
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        yy, xx = cy+dy, cx+dx
                        if 0 <= yy < h and 0 <= xx < w and mask[yy, xx] and not seen[yy, xx]:
                            seen[yy, xx] = True
                            queue.append((yy, xx))
            if len(component) > len(largest):
                largest = component
        keep = np.zeros(mask.shape, dtype=bool)
        if largest:
            ys, xs = zip(*largest)
            keep[list(ys), list(xs)] = True
        # Retain faint antialiased pixels adjacent to the main body.
        padded = np.pad(keep, 1)
        adjacent = np.zeros_like(keep)
        for dy in range(3):
            for dx in range(3):
                adjacent |= padded[dy:dy+h, dx:dx+w]
        out[~(keep | (adjacent & ~mask))] = 0
    if look_id in ["orc_dps_blade", "elf_healer_elder", "orc_healer_elder"]:
        rgb = out[..., :3].astype(np.int16)
        r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
        fringe = (out[..., 3] > 0) & (r > 80) & (b > 60) & (r-g > 35) & (b-g > 35)
        gray = np.clip((r*.3+g*.4+b*.3)*.8, 0, 255).astype(np.uint8)
        for channel in range(3):
            out[..., channel][fringe] = gray[fringe]
    return out


def lean_body(body, pivot_y, amount):
    out = np.zeros_like(body)
    w = body.shape[1]
    for y in range(body.shape[0]):
        dx = int(round(amount * max(0, pivot_y-y) / max(pivot_y, 1)))
        if dx > 0:
            out[y, dx:] = body[y, :w-dx]
        elif dx < 0:
            out[y, :dx] = body[y, -dx:]
        else:
            out[y] = body[y]
    return out


def main():
    looks = json.loads((ROOT/"data/combat/look_kits.json").read_text())["kits"]
    pivots = json.loads((ROOT/"data/combat/sprite_pivots.json").read_text())["members"]
    skills = json.loads((ROOT/"data/skills/core_skills.json").read_text())
    manifest_path = ROOT/"data/skills/skill_frames.json"
    manifest = json.loads(manifest_path.read_text())

    for look_id, look in looks.items():
        if look.get("race") not in ["elf", "orc"]:
            continue
        source = ROOT/look["combat_dir"].replace("res://", "")
        if not (source/"combat_00.png").exists():
            continue
        pivot = pivots[look_id]
        sw, sh = pivot["canvas"]
        raw = subprocess.check_output([
            "ffmpeg", "-v", "error", "-i", str(source/"combat_%02d.png"),
            "-f", "rawvideo", "-pix_fmt", "rgba", "-"
        ])
        bodies = np.frombuffer(raw, np.uint8).reshape(-1, sh, sw, 4)
        bodies = np.stack([clean_body(body, look_id, look["job"]) for body in bodies])
        px, py = pivot["pivot"]
        job = look["job"]
        owned = manifest["members"].setdefault(look_id, {})
        for sid in skills["jobs"][job]:
            folder = f"assets/sprites/skills/frames/members/{look_id}/{sid}"
            out = ROOT/folder
            out.mkdir(parents=True, exist_ok=True)
            names = []
            union = np.zeros((H, W), dtype=bool)
            for frame, body_index in enumerate(SEQUENCES[job]):
                kind = skills["skills"][sid]["kind"]
                if kind in ["guard", "buff_party", "shield"] and frame in [0, 1, 10, 11]:
                    body_index = frame % 2
                shift = 0
                if kind == "dash":
                    shift = [0, 0, -3, -5, 5, 13, 20, 22, 18, 12, 5, 0][frame]
                if look_id in ["elf_healer_elder", "orc_healer_elder"] and body_index == 6:
                    # Source frame 6 separates the staff head from the character.
                    body_index = 5
                body = bodies[body_index]
                if job == "mage":
                    # The idle frame holds an intact staff; other source poses break it apart.
                    lean = [0, -1, -2, -3, -3, 2, 5, 6, 4, 2, 1, 0][frame]
                    body = lean_body(bodies[0], py, lean)
                muzzle = (FX+pivot["muzzle"][0]+shift, FY+pivot["muzzle"][1])
                back, front = effects(sid, frame, pivot["body_height"], muzzle)
                image = back.image.copy()
                blend(image, body, int(FX-px+shift), int(FY-py))
                blend(image, front.image)
                name = f"frame_{frame:02d}.png"
                write_png(out/name, image)
                names.append(name)
                union |= image[..., 3] > 10
            ys, xs = np.where(union)
            x0, y0 = int(xs.min()), int(ys.min())
            bounds = [x0, y0, int(xs.max())+1-x0, int(ys.max())+1-y0]
            owned[sid] = {
                "name": skills["skills"][sid]["name"],
                "dir": "res://"+folder,
                "frames": names,
                "impact_frame": 7,
                # One drawn slash per hit.
                **({"hit_frames": [4, 6, 8]} if sid == "SK_DPS_001" else {}),
                "anchor": [FX/W, FY/H],
                # The combat visual root already applies this kit's sprite scale.
                "scale": 1.0,
                "preview_bounds": bounds,
            }
        print(look_id, flush=True)
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2)+"\n")


if __name__ == "__main__":
    main()
