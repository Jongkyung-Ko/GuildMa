#!/usr/bin/env python3
"""Builds the marks and sounds that show a skill landing on its target in the hunt.

  python3 tools/build_skill_target_fx.py

Writes assets/sprites/vfx/skill_target/*.png and assets/audio/sfx/skill/target_*.wav.
Needs numpy, scipy and Pillow. The output is the same on every run.
Drawn by scripts/combat/skill_target_fx.gd, played by AudioManager.play_skill_target().
"""
import math
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.signal import butter, sosfilt

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets/sprites/vfx/skill_target"
SFX = ROOT / "assets/audio/sfx/skill"
CELL = 48  # Icon size. The field shows them at about half of it.
SS = 8  # Drawn larger, then shrunk, for soft edges.


# --- Pictures ---------------------------------------------------------------

def icon(name, shapes, outline, width=2.6):
    """shapes: [(points in 0..48, colour)]. The first one carries the dark outline."""
    big = Image.new("RGBA", (CELL * SS, CELL * SS))
    d = ImageDraw.Draw(big)
    edge = [(x * SS, y * SS) for x, y in shapes[0][0]]
    d.polygon(edge, fill=outline)
    d.line(edge + edge[:2], fill=outline, width=int(width * 2 * SS), joint="curve")
    for pts, colour in shapes:
        d.polygon([(x * SS, y * SS) for x, y in pts], fill=colour)
    big.resize((CELL, CELL), Image.LANCZOS).save(ART / f"{name}.png")


def star_points(n, outer, inner, turn=-90.0, c=24.0):
    out = []
    for i in range(n * 2):
        r = outer if i % 2 == 0 else inner
        a = math.radians(turn + i * 180.0 / n)
        out.append((c + r * math.cos(a), c + r * math.sin(a)))
    return out


def scaled(pts, k, dx=0.0, dy=0.0, c=24.0):
    return [(c + (x - c) * k + dx, c + (y - c) * k + dy) for x, y in pts]


def build_icons():
    star = star_points(5, 20, 9)
    icon("star", [(star, "#ffb41f"), (scaled(star, 0.74, 0, -0.5), "#ffe14d"),
                  (scaled(star, 0.36, -1.5, -2.5), "#fffbe0")], "#5a2a08")
    a, b = 6.0, 18.0
    cross = [(24 - a, 24 - b), (24 + a, 24 - b), (24 + a, 24 - a), (24 + b, 24 - a), (24 + b, 24 + a), (24 + a, 24 + a),
             (24 + a, 24 + b), (24 - a, 24 + b), (24 - a, 24 + a), (24 - b, 24 + a), (24 - b, 24 - a), (24 - a, 24 - a)]
    a, b = 3.0, 15.0
    core = [(24 - a, 24 - b), (24 + a, 24 - b), (24 + a, 24 - a), (24 + b, 24 - a), (24 + b, 24 + a), (24 + a, 24 + a),
            (24 + a, 24 + b), (24 - a, 24 + b), (24 - a, 24 + a), (24 - b, 24 + a), (24 - b, 24 - a), (24 - a, 24 - a)]
    icon("plus", [(cross, "#4db4ff"), (core, "#effaff")], "#0e3a78")
    up = [(24, 6), (42, 25), (32, 25), (32, 41), (16, 41), (16, 25), (6, 25)]
    icon("arrow_up", [(up, "#ff6a2b"), (scaled(up, 0.66), "#ffd37a")], "#5c1606")
    down = [(x, 48 - y) for x, y in up]
    icon("arrow_down", [(down, "#8d4be0"), (scaled(down, 0.66), "#dcb8ff")], "#2b0f52")
    shield = [(24, 5), (41, 11), (40, 27), (33, 37), (24, 44), (15, 37), (8, 27), (7, 11)]
    icon("shield", [(shield, "#e8b23a"), (scaled(shield, 0.74), "#fff0b8"),
                    ([(24, 10), (36, 14.5), (35, 26), (30, 33.5), (24, 38)], "#f4cf68")], "#55370a")
    rune = star_points(4, 20, 8)
    icon("rune", [(rune, "#a04bff"), (scaled(rune, 0.62), "#f3dcff")], "#31105f", 2.0)
    spark = star_points(4, 23, 4.5)
    icon("spark", [(spark, "#ffe9a8"), (scaled(spark, 0.7), "#ffffff")], "#b8651b", 0.9)
    flame = [(25, 3), (31, 12), (33, 18), (37, 15), (40, 25), (37, 37), (30, 44), (18, 44), (10, 37), (8, 27), (13, 17), (17, 22), (20, 12)]
    icon("flame", [(flame, "#f0481c"), (scaled(flame, 0.7, 0, 5), "#ff9d24"), (scaled(flame, 0.4, 0, 10), "#fff2a6")], "#5a0f08", 1.8)

    # Snow crystal: three bars with side twigs, blue edge under a white core.
    big = Image.new("RGBA", (CELL * SS, CELL * SS))
    d = ImageDraw.Draw(big)
    for colour, w in (("#1c5f9e", 8.4), ("#7fd6ff", 5.2), ("#f4fdff", 2.4)):
        for k in range(6):
            t = math.radians(k * 60 - 90)
            ray = lambda r, off=0.0: ((24 + r * math.cos(t) - off * math.sin(t)) * SS, (24 + r * math.sin(t) + off * math.cos(t)) * SS)
            d.line([ray(0), ray(18)], fill=colour, width=int(w * SS))
            for side in (-1, 1):
                d.line([ray(9.5), ray(15, side * 6)], fill=colour, width=int(w * 0.8 * SS))
            for p in (ray(18), ray(15, 6), ray(15, -6)):
                r = w * 0.45 * SS
                d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=colour)
    big.resize((CELL, CELL), Image.LANCZOS).save(ART / "flake.png")


def white(alpha, name):
    """White picture; the game tints it."""
    a = (np.clip(alpha, 0, 1) * 255).round().astype(np.uint8)
    rgb = np.full(a.shape, 255, np.uint8)
    Image.fromarray(np.dstack([rgb, rgb, rgb, a]), "RGBA").save(ART / f"{name}.png")


def build_shapes():
    y, x = np.mgrid[0:128, 0:128]
    r = np.hypot(x - 63.5, y - 63.5) / 63.5
    white(np.clip(1 - r, 0, 1) ** 1.8, "glow")
    white(np.exp(-((r - 0.82) / 0.07) ** 2) + 0.35 * np.exp(-((r - 0.74) / 0.16) ** 2) * (r < 1), "ring")
    # Bubble: thin bright rim, faint inside, highlight at the upper left.
    rim = np.exp(-((r - 0.93) / 0.035) ** 2)
    inner = np.where(r < 0.95, 0.10 + 0.42 * r ** 5, 0)
    hx, hy = (x - 63.5) / 63.5, (y - 63.5) / 63.5
    angle = np.arctan2(hy, hx)
    shine = np.exp(-((r - 0.76) / 0.05) ** 2) * np.exp(-((angle + 2.3) / 0.38) ** 2)
    glint = np.exp(-((r - 0.76) / 0.04) ** 2) * np.exp(-((angle + 1.55) / 0.09) ** 2)
    white(np.where(r <= 1.0, rim * 0.9 + inner + shine * 0.9 + glint * 0.8, 0), "bubble")


# --- Sounds -----------------------------------------------------------------

RATE = 44100
RNG = np.random.default_rng(20270101)


def times(sec):
    return np.arange(int(sec * RATE)) / RATE


def decay(t, tau, attack=0.004):
    return np.minimum(t / attack, 1.0) * np.exp(-t / tau)


def band(x, low, high):
    return sosfilt(butter(2, [low, high], "bandpass", fs=RATE, output="sos"), x)


def bell(freq, sec, tau, partials=((1, 1.0), (2.0, 0.35), (3.01, 0.16), (4.2, 0.08))):
    t = times(sec)
    return sum(a * np.sin(2 * np.pi * freq * k * t) * decay(t, tau / (0.6 + 0.4 * k)) for k, a in partials)


def sweep(f0, f1, sec, shape=1.0):
    t = times(sec)
    f = f0 + (f1 - f0) * (t / sec) ** shape
    return 2 * np.pi * np.cumsum(f) / RATE


def mix(sec, parts):
    out = np.zeros(int(sec * RATE))
    for at, gain, s in parts:
        i = int(at * RATE)
        s = s[: max(0, len(out) - i)]
        out[i:i + len(s)] += gain * s
    return out


def save(name, x, loud):
    """Same loudness for the same kind of sound; never over -2 dB peak."""
    fade = int(0.03 * RATE)
    x = x - x.mean()
    x[-fade:] *= np.linspace(1, 0, fade)
    x *= loud / np.sqrt(np.mean(x ** 2))
    limit = 10 ** (-2 / 20)
    x = np.tanh(x / limit) * limit
    with wave.open(str(SFX / f"target_{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def build_sounds():
    # Heal: three rising bells and a soft shimmer.
    shimmer = band(RNG.standard_normal(int(0.8 * RATE)), 5000, 9000) * np.sin(np.pi * times(0.8) / 0.8) ** 2
    save("heal", mix(1.0, [(0.0, 0.8, bell(783.99, 0.9, 0.30)), (0.09, 0.8, bell(987.77, 0.85, 0.30)),
                           (0.18, 1.0, bell(1318.51, 0.8, 0.34)), (0.05, 0.10, shimmer)]), 0.13)
    # Shield: a glassy swell that closes with a ping.
    t = times(0.75)
    swell = sum(np.sin(sweep(f * 0.7, f, 0.75, 0.5)) for f in (440.0, 660.0, 880.0)) / 3
    save("shield", mix(0.8, [(0.0, 1.0, swell * np.minimum(t / 0.16, 1) * np.exp(-t / 0.26)), (0.16, 0.6, bell(1760, 0.6, 0.2))]), 0.13)
    # Attack up: two quick horn notes.
    def horn(f, sec, tau):
        h = times(sec)
        wob = 2 * np.pi * f * h + 0.15 * np.sin(2 * np.pi * 6 * h)
        return sum(np.sin(k * wob) / k ** 1.25 for k in range(1, 9)) * decay(h, tau, 0.02)
    save("attack_up", mix(0.62, [(0.0, 0.8, horn(293.66, 0.2, 0.12)), (0.12, 1.0, horn(440.0, 0.5, 0.2)), (0.12, 0.5, horn(587.33, 0.5, 0.18))]), 0.13)
    # Defence up: struck steel.
    steel = bell(311, 0.7, 0.24, ((1, 1.0), (1.48, 0.7), (2.09, 0.55), (2.96, 0.5), (4.37, 0.35), (6.1, 0.2)))
    save("defense_up", mix(0.7, [(0.0, 1.0, steel), (0.0, 0.5, band(RNG.standard_normal(2200), 2500, 7000) * decay(times(2200 / RATE), 0.012, 0.001))]), 0.12)
    # Taunt: a growl that jumps up, then dizzy stars.
    def growl(f0, f1, sec):
        p = sweep(f0, f1, sec)
        g = times(sec)
        return np.tanh(2.2 * (np.sin(p) + 0.5 * np.sin(2 * p) + 0.3 * np.sin(3 * p))) * (0.75 + 0.25 * np.sin(2 * np.pi * 38 * g)) * np.sin(np.pi * np.minimum(g / sec, 1)) ** 0.5
    stars = [(0.27 + 0.085 * i, 0.55, bell(f, 0.3, 0.09)) for i, f in enumerate((1567.98, 2093.0, 1567.98, 2093.0))]
    save("taunt", mix(0.8, [(0.0, 0.7, growl(170, 250, 0.11)), (0.13, 0.9, growl(230, 420, 0.17))] + stars), 0.14)
    # Arcane bolt: a falling zap.
    a = times(0.4)
    zap = np.sin(sweep(1900, 260, 0.4, 0.45) + 3.0 * np.sin(sweep(700, 90, 0.4, 0.5)))
    save("arcane", mix(0.42, [(0.0, 1.0, zap * decay(a, 0.11, 0.002)), (0.0, 0.5, band(RNG.standard_normal(len(a)), 1200, 5000) * decay(a, 0.04, 0.001))]), 0.14)
    # Fire: a thump and a roar with crackle.
    f = times(0.7)
    roar = band(RNG.standard_normal(len(f)), 120, 1400) * decay(f, 0.17, 0.008)
    crack = band(RNG.standard_normal(len(f)) * (RNG.random(len(f)) > 0.996), 1500, 7000) * np.exp(-f / 0.3)
    save("fire", mix(0.7, [(0.0, 1.1, np.sin(sweep(150, 42, 0.3, 0.5)) * decay(times(0.3), 0.1, 0.003)), (0.0, 2.2, roar), (0.05, 5.0, crack)]), 0.16)
    # Ice: a crack, then small glass chimes.
    chimes = [(0.02 + 0.045 * i, 0.5, bell(fr, 0.3, 0.07, ((1, 1.0), (2.76, 0.4)))) for i, fr in enumerate((3136, 2637, 3520, 2349, 2794))]
    save("ice", mix(0.55, [(0.0, 1.6, band(RNG.standard_normal(3000), 2500, 9000) * decay(times(3000 / RATE), 0.016, 0.001))] + chimes), 0.11)
    # Blade or blunt hit from a skill: a short cut with a metal edge.
    s = times(0.24)
    cut = band(RNG.standard_normal(len(s)), 1800, 8500) * decay(s, 0.032, 0.002)
    save("strike", mix(0.26, [(0.0, 2.0, cut), (0.0, 1.0, np.sin(sweep(210, 70, 0.15, 0.6)) * decay(times(0.15), 0.05, 0.002)),
                              (0.01, 0.35, bell(2450, 0.2, 0.05, ((1, 1.0), (1.51, 0.7), (2.3, 0.4))))]), 0.13)
    # Slow or curse: a low sinking wobble.
    h = times(0.65)
    sink = np.sin(sweep(330, 110, 0.65, 0.6) + 1.6 * np.sin(2 * np.pi * 11 * h)) + 0.6 * np.sin(sweep(349, 104, 0.65, 0.6))
    save("curse", sink * decay(h, 0.24, 0.02), 0.13)


if __name__ == "__main__":
    ART.mkdir(parents=True, exist_ok=True)
    build_icons()
    build_shapes()
    build_sounds()
