#!/usr/bin/env python3
"""Generate the spoken skill chants in assets/audio/sfx/skill/chant_SK_*.wav.

Text-to-speech: Supertonic 2 (Supertone) through sherpa-onnx, then a shout treatment.
Each take is random. The script renders many and keeps the highest-pitched one that a speech
recognizer reads back as the intended words, so a rerun gives a new recording.

  pip install sherpa-onnx soundfile librosa scipy numpy      (ffmpeg with rubberband on PATH)
  Models: https://github.com/k2-fsa/sherpa-onnx/releases
    tts-models/sherpa-onnx-supertonic-tts-int8-2026-03-06.tar.bz2
    asr-models/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2024-07-17.tar.bz2
  python3 tools/build_skill_chants.py --models DIR [SK_MAG_002 ...]
"""
import argparse
import difflib
import os
import re
import subprocess
import tempfile
from pathlib import Path

import librosa
import numpy as np
import sherpa_onnx as so
import soundfile as sf
from scipy.signal import butter, fftconvolve, sosfilt

OUT = Path(__file__).resolve().parent.parent / "assets/audio/sfx/skill"
RATE = 44100
MAX_SPEECH = 0.85  # seconds, before the short tail
TAIL = 0.25
LEVEL = 0.11  # RMS, in line with the recorded f*_ and m_ voices in the same folder
# Voice id and pitch-up choices in semitones, per job.
VOICES = {"MAG": (3, (3, 4.5, 6)), "HLR": (0, (3, 4.5, 6)), "TNK": (9, (2, 3.5, 5)), "LRD": (7, (2, 3.5, 5))}
LINES = {
    "SK_LRD_001": "Attack, now!",
    "SK_LRD_002": "Hold the line!",
    "SK_LRD_003": "Charge!",
    "SK_TNK_001": "Shield Block!",
    "SK_TNK_002": "Come, fight me!",
    "SK_TNK_003": "Stand firm!",
    "SK_HLR_001": "Heal!",
    "SK_HLR_002": "Blessing!",
    "SK_HLR_003": "Barrier!",
    "SK_MAG_001": "Mana Bolt!",
    "SK_MAG_002": "Fireball!",
    "SK_MAG_003": "Frost Bolt!",
}


def letters(text):
    return re.sub("[^a-z]", "", text.lower())


def trim(a):
    i = np.where(abs(a) > 0.008 * abs(a).max())[0]
    return a[max(0, i[0] - 600): i[-1] + 1200]


def stretch(a, semitones, tempo=1.0):
    with tempfile.TemporaryDirectory() as d:
        sf.write(f"{d}/i.wav", a, RATE)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f"{d}/i.wav", "-af",
                        f"rubberband=pitch={2 ** (semitones / 12)}:tempo={tempo}:formant=preserved",
                        f"{d}/o.wav"], check=True)
        return sf.read(f"{d}/o.wav")[0]


def band(a, lo, hi):
    return sosfilt(butter(2, [lo, hi], "band", fs=RATE, output="sos"), a)


def shout(v):
    """Level the voice, add bite and a short room, and end on a fade."""
    env = np.sqrt(np.convolve(v ** 2, np.ones(900) / 900, "same")) + 0.02
    v = v * (env / env.max()) ** -0.45
    v = v + 0.6 * band(v, 1800, 5000)
    v = np.tanh(2.6 * v / abs(v).max())
    n = len(v) + int(TAIL * RATE)
    dry = np.pad(v, (0, n - len(v)))
    t = np.arange(int(0.6 * RATE)) / RATE
    room = band(np.random.default_rng(3).standard_normal(len(t)) * 10 ** (-3 * t / 0.5), 180, 4500)
    room[: int(0.02 * RATE)] = 0
    o = dry + 0.22 * fftconvolve(dry, room / np.sqrt((room ** 2).sum()))[:n]
    fade = int(0.22 * RATE)
    o[-fade:] *= np.linspace(1, 0, fade) ** 1.5
    return o * LEVEL / np.sqrt((o ** 2).mean())


def pitch(a):
    f = librosa.pyin(a[::2].astype(float), fmin=60, fmax=500, sr=RATE // 2)[0]
    f = f[~np.isnan(f)]
    return float(np.percentile(f, 80)) if len(f) else 0.0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--models", required=True)
    ap.add_argument("--tries", type=int, default=2, help="takes per wording and speed")
    ap.add_argument("ids", nargs="*")
    args = ap.parse_args()
    d = os.path.join(args.models, "sherpa-onnx-supertonic-tts-int8-2026-03-06") + "/"
    tts = so.OfflineTts(so.OfflineTtsConfig(model=so.OfflineTtsModelConfig(
        supertonic=so.OfflineTtsSupertonicModelConfig(
            duration_predictor=d + "duration_predictor.int8.onnx", text_encoder=d + "text_encoder.int8.onnx",
            vector_estimator=d + "vector_estimator.int8.onnx", vocoder=d + "vocoder.int8.onnx",
            tts_json=d + "tts.json", unicode_indexer=d + "unicode_indexer.bin", voice_style=d + "voice.bin"),
        num_threads=2)))
    d = os.path.join(args.models, "sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2024-07-17") + "/"
    asr = [so.OfflineRecognizer.from_sense_voice(model=d + "model.int8.onnx", tokens=d + "tokens.txt",
                                                 language=lang, use_itn=False) for lang in ("en", "auto")]

    def heard(a):
        a = librosa.resample(a.astype(np.float32), orig_sr=RATE, target_sr=16000)
        out = []
        for r in asr:
            s = r.create_stream()
            s.accept_waveform(16000, np.pad(a, 4000))
            r.decode_stream(s)
            out.append(s.result.text)
        return out

    for sid in args.ids or LINES:
        line = LINES[sid]
        voice, ups = VOICES[sid[3:6]]
        takes = []
        for text in (line, line.upper(), line[:-1] + "!!", line.replace(" ", ", ", 1)) if sid[3:6] == "MAG" else (line, line.upper(), line[:-1] + "!!"):
            for speed in (0.95, 1.1, 1.25):
                for _ in range(args.tries):
                    g = so.GenerationConfig()
                    g.sid, g.speed, g.num_steps, g.extra = voice, speed, 20, {"lang": "en"}
                    v = trim(np.array(tts.generate(text, g).samples))
                    base = pitch(v)
                    for up in ups:
                        o = shout(stretch(v, up, max(1.0, len(v) / RATE / MAX_SPEECH)))
                        h = heard(o)
                        score = sum(difflib.SequenceMatcher(None, letters(x), letters(line)).ratio() for x in h)
                        takes.append((round(score, 2), round(base * 2 ** (up / 12)), h, o))
        best = max(takes, key=lambda t: t[:2])
        sf.write(OUT / f"chant_{sid}.wav", best[3], RATE, subtype="PCM_16")
        print(sid, line, f"{len(best[3]) / RATE:.2f}s", best[:3],
              f"clear {sum(t[0] >= 2 for t in takes)}/{len(takes)}", flush=True)


if __name__ == "__main__":
    main()
