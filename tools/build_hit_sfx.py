#!/usr/bin/env python3
"""Synthesize the hunt hit sounds (assets/audio/sfx/hit/*.wav). Original work, no samples used.

python3 tools/build_hit_sfx.py
Each family has a few takes, so repeated hits do not sound stamped. 44.1 kHz mono, 16 bit.
"""
from pathlib import Path
import wave

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = Path("assets/audio/sfx/hit")


def t_of(sec):
    return np.arange(int(SR * sec)) / SR


def noise(rng, sec):
    return rng.uniform(-1, 1, int(SR * sec))


def band(x, lo, hi, order=2):
    if lo <= 20:
        sos = butter(order, hi, "lowpass", fs=SR, output="sos")
    elif hi >= SR / 2 - 100:
        sos = butter(order, lo, "highpass", fs=SR, output="sos")
    else:
        sos = butter(order, [lo, hi], "bandpass", fs=SR, output="sos")
    return sosfilt(sos, x)


def decay(sec, tau, attack=0.001):
    t = t_of(sec)
    return np.minimum(t / attack, 1.0) * np.exp(-t / tau)


def drop(sec, f0, f1, tau):
    """Sine falling from f0 to f1: the body of a thump."""
    t = t_of(sec)
    freq = f1 + (f0 - f1) * np.exp(-t / tau)
    return np.sin(2 * np.pi * np.cumsum(freq) / SR)


def ring(rng, sec, partials, tau):
    """Inharmonic metal ring; higher partials die first."""
    t = t_of(sec)
    out = np.zeros_like(t)
    for i, f in enumerate(partials):
        out += np.sin(2 * np.pi * f * rng.uniform(0.985, 1.015) * t + rng.uniform(0, 6.28)) * np.exp(-t / (tau / (1 + 0.45 * i))) / (1 + 0.5 * i)
    return out


def whoosh(rng, sec, lo, hi, peak):
    """Air moved by the weapon: noise that swells until `peak` and falls off."""
    t = t_of(sec)
    env = np.where(t < peak, (t / peak) ** 2, np.exp(-(t - peak) / 0.03))
    return band(noise(rng, sec), lo, hi) * env


def mix(sec, *parts):
    """parts: (signal, gain, start seconds). Each part is brought to full scale first, so gains compare."""
    out = np.zeros(int(SR * sec))
    for sig, gain, at in parts:
        i = int(SR * at)
        sig = sig / np.max(np.abs(sig))
        n = min(len(sig), len(out) - i)
        out[i:i + n] += sig[:n] * gain
    return out


def finish(x, peak_db, drive=1.0):
    x = np.tanh(x / np.max(np.abs(x)) * drive)
    x = band(x, 35, SR / 2)
    fade = int(SR * 0.012)
    x[-fade:] *= np.linspace(1, 0, fade)
    return x / np.max(np.abs(x)) * 10 ** (peak_db / 20)


def slash(rng, v):
    sec, hit = 0.30, 0.035
    return finish(mix(
        sec,
        (whoosh(rng, 0.14, 1800, 7000, hit), 0.45, 0.0),
        (band(noise(rng, 0.10), 2600, 11000) * decay(0.10, 0.018), 1.0, hit),
        (band(noise(rng, 0.10), 500, 1800) * decay(0.10, 0.026), 0.8, hit),
        (ring(rng, 0.22, [2350 + 180 * v, 3720 + 150 * v, 5480, 7350], 0.06), 0.28, hit),
        (drop(0.14, 190, 85, 0.02) * decay(0.14, 0.035), 0.5, hit),
    ), -3.0, 1.6)


def blunt(rng, v):
    sec = 0.36
    return finish(mix(
        sec,
        (drop(0.34, 210 - 15 * v, 58, 0.028) * decay(0.34, 0.07), 0.9, 0.0),
        (band(noise(rng, 0.16), 250, 1500) * decay(0.16, 0.034), 1.0, 0.0),
        (band(noise(rng, 0.03), 1800, 6500) * decay(0.03, 0.006), 0.55, 0.0),
        (ring(rng, 0.2, [520 + 40 * v, 930, 1490], 0.05), 0.35, 0.002),
    ), -2.0, 2.2)


def claw(rng, v):
    sec = 0.24
    gap = 0.018 + 0.004 * v
    rip = lambda: band(noise(rng, 0.06), 900, 5200) * decay(0.06, 0.012)
    return finish(mix(
        sec,
        (rip(), 0.9, 0.0), (rip(), 0.8, gap), (rip(), 0.6, gap * 2),
        (drop(0.16, 170, 75, 0.02) * decay(0.16, 0.034), 0.55, 0.004),
        (band(noise(rng, 0.09), 200, 900) * decay(0.09, 0.022), 0.7, 0.004),
    ), -5.0, 1.5)


def shot(rng, v):
    """Bow string and the arrow leaving."""
    sec = 0.30
    t = t_of(0.18)
    f = 196 + 10 * v
    string = sum(np.sin(2 * np.pi * f * k * t) * np.exp(-t / (0.06 / k)) / k for k in (1, 2, 3, 4, 5))
    return finish(mix(
        sec,
        (string, 0.6, 0.0),
        (band(noise(rng, 0.02), 1500, 6000) * decay(0.02, 0.004), 0.6, 0.0),
        (whoosh(rng, 0.24, 2200, 8500, 0.05), 0.5, 0.01),
    ), -6.0, 1.3)


def arrow(rng, v):
    """Arrow head biting in, with a short shaft wobble."""
    sec = 0.26
    t = t_of(0.2)
    shaft = np.sin(2 * np.pi * (430 + 30 * v) * t) * (0.6 + 0.4 * np.sin(2 * np.pi * 46 * t)) * np.exp(-t / 0.045)
    return finish(mix(
        sec,
        (band(noise(rng, 0.03), 1600, 8000) * decay(0.03, 0.006), 0.7, 0.0),
        (shaft, 0.55, 0.001),
        (drop(0.14, 230, 95, 0.015) * decay(0.14, 0.03), 0.55, 0.0),
        (band(noise(rng, 0.07), 300, 1500) * decay(0.07, 0.018), 0.8, 0.0),
    ), -3.5, 1.5)


def magic(rng, v):
    """Burst of a spell: a low push, a hiss that closes, and a short shimmer."""
    sec = 0.55
    n = noise(rng, 0.45)
    t = t_of(0.45)
    close = np.exp(-t / 0.05)
    hiss = band(n, 1500, 9000) * close + band(n, 150, 1500) * np.exp(-t / 0.12)
    shimmer = ring(rng, 0.5, [880 + 50 * v, 1320 + 60 * v, 1975, 2640], 0.16)
    return finish(mix(
        sec,
        (hiss * np.minimum(t / 0.004, 1), 1.0, 0.0),
        (drop(0.4, 150, 48, 0.05) * decay(0.4, 0.09, 0.003), 0.6, 0.0),
        (shimmer, 0.3, 0.01),
    ), -3.0, 1.6)


def crit(rng, v):
    """Laid over the family sound: a bright edge and a deep punch."""
    sec = 0.50
    return finish(mix(
        sec,
        (ring(rng, 0.46, [1870 + 90 * v, 2790 + 120 * v, 4210, 5930, 8120], 0.17), 0.75, 0.0),
        (band(noise(rng, 0.05), 3000, 12000) * decay(0.05, 0.008), 0.6, 0.0),
        (drop(0.36, 130, 44, 0.04) * decay(0.36, 0.08), 0.6, 0.0),
    ), -3.5, 1.5)


def kill(rng, v):
    """Laid over the family sound on the last blow."""
    sec = 0.50
    return finish(mix(
        sec,
        (drop(0.48, 155 - 10 * v, 40, 0.05) * decay(0.48, 0.12), 0.9, 0.0),
        (band(noise(rng, 0.35), 180, 1300) * decay(0.35, 0.07), 1.0, 0.0),
        (band(noise(rng, 0.05), 900, 4200) * decay(0.05, 0.01), 0.5, 0.0),
    ), -2.0, 2.4)


def fall(rng, v):
    """A body landing on dirt."""
    sec = 0.34
    return finish(mix(
        sec,
        (drop(0.2, 115, 55, 0.02) * decay(0.2, 0.045, 0.003), 0.7, 0.0),
        (band(noise(rng, 0.3), 250, 1700) * decay(0.3, 0.05, 0.004), 0.9, 0.0),
        (drop(0.12, 100, 60, 0.02) * decay(0.12, 0.03, 0.003), 0.4, 0.085 + 0.01 * v),
        (band(noise(rng, 0.15), 1500, 5000) * decay(0.15, 0.035, 0.01), 0.3, 0.02),
    ), -7.0, 1.3)


TAKES = {slash: 3, blunt: 3, claw: 3, shot: 2, arrow: 3, magic: 3, crit: 2, kill: 2, fall: 2}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for make, takes in TAKES.items():
        for v in range(takes):
            rng = np.random.default_rng([sum(map(ord, make.__name__)), v])
            data = np.round(make(rng, v) * 32767).astype("<i2")
            with wave.open(str(OUT / f"{make.__name__}{v + 1}.wav"), "wb") as w:
                w.setparams((1, 2, SR, len(data), "NONE", ""))
                w.writeframes(data.tobytes())


if __name__ == "__main__":
    main()
