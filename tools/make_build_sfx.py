#!/usr/bin/env python3
"""Synthesizes the build-mode sound effects (no samples, free to use with the game).

    python3 tools/make_build_sfx.py   # writes audio/build_*.wav

build_place   wooden thunk when furniture is put down
build_sell    soft descending whoosh with a little chime
build_rotate  short airy swish
build_select  light pop when picking an item
build_undo    quick rewind blip
build_deny    gentle low bonk when something doesn't fit
"""
import os
import wave

import numpy as np

SR = 44100
rng = np.random.default_rng(5)


def t_of(sec):
    return np.arange(int(sec * SR)) / SR


def env(n, attack, decay):
    t = np.arange(n) / SR
    return np.minimum(t / max(attack, 1e-4), 1.0) * np.exp(-t / max(decay, 1e-4))


def bandnoise(n, lo, hi):
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec *= ((f > lo) & (f < hi)).astype(float)
    return np.fft.irfft(spec, n) / 3.0


def sweep(f0, f1, sec):
    t = t_of(sec)
    f = f0 * (f1 / f0) ** (t / sec)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def write(name, sig, level=0.8):
    sig = sig / max(np.max(np.abs(sig)), 1e-6) * level
    fade = int(0.004 * SR)
    sig[-fade:] *= np.linspace(1, 0, fade)
    pcm = (np.clip(sig, -1, 1) * 32767).astype(np.int16)
    os.makedirs("audio", exist_ok=True)
    with wave.open(f"audio/{name}.wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("wrote", f"audio/{name}.wav")


def place():
    n = int(0.38 * SR)
    thump = sweep(110, 52, 0.38) * env(n, 0.002, 0.09)
    body = np.sin(2 * np.pi * 185 * t_of(0.38)) * env(n, 0.001, 0.05) * 0.45
    knock = bandnoise(n, 900, 4000) * env(n, 0.0005, 0.012) * 1.6
    return thump + body + knock


def sell():
    n = int(0.55 * SR)
    whoosh = bandnoise(n, 400, 3000) * np.sin(np.linspace(0, np.pi, n)) ** 2 * 0.9
    swoop = sweep(900, 260, 0.55) * env(n, 0.02, 0.25) * 0.35
    chime = np.zeros(n)
    for k, f in enumerate([1568, 2093]):
        i0 = int((0.16 + k * 0.08) * SR)
        m = n - i0
        chime[i0:] += np.sin(2 * np.pi * f * t_of(m / SR)) * env(m, 0.002, 0.12) * 0.35
    return whoosh + swoop + chime


def rotate():
    n = int(0.26 * SR)
    x = bandnoise(n, 1200, 6000) * np.sin(np.linspace(0, np.pi, n)) ** 1.5
    return x + sweep(500, 900, 0.26) * env(n, 0.03, 0.08) * 0.15


def select():
    n = int(0.14 * SR)
    return sweep(620, 980, 0.14) * env(n, 0.002, 0.04) + bandnoise(n, 2000, 6000) * env(n, 0.0005, 0.006)


def undo():
    n = int(0.3 * SR)
    a = sweep(880, 520, 0.12)
    b = sweep(660, 330, 0.16)
    sig = np.zeros(n)
    sig[: len(a)] += a * env(len(a), 0.002, 0.05)
    sig[int(0.11 * SR): int(0.11 * SR) + len(b)] += b * env(len(b), 0.002, 0.07)
    return sig


def deny():
    n = int(0.3 * SR)
    t = t_of(0.3)
    tone = (np.sin(2 * np.pi * 196 * t) + 0.5 * np.sin(2 * np.pi * 207 * t)) * env(n, 0.003, 0.08)
    tone2 = np.zeros(n)
    i0 = int(0.12 * SR)
    tone2[i0:] = np.sin(2 * np.pi * 147 * t[: n - i0]) * env(n - i0, 0.003, 0.09)
    return tone + tone2


if __name__ == "__main__":
    write("build_place", place(), 0.85)
    write("build_sell", sell(), 0.7)
    write("build_rotate", rotate(), 0.6)
    write("build_select", select(), 0.55)
    write("build_undo", undo(), 0.6)
    write("build_deny", deny(), 0.6)
