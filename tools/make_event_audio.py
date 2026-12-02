#!/usr/bin/env python3
"""Synthesizes the music and jingles for special events (uses tools/make_music.py's instruments).

    python3 tools/make_event_audio.py

  audio/music_festival.ogg  - a bright festival loop (gong, drums, marimba and bells in a
                              pentatonic scale, 126 bpm) that plays during a festival rush
  audio/jingle_festival.wav - gong and drum roll when a festival starts
  audio/jingle_wedding.wav  - wedding bells
  audio/jingle_judges.wav   - a short fanfare for the award judges
"""
import os
import sys
import wave

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_music as mm  # noqa: E402

SR = mm.SR
rng = np.random.default_rng(11)


def gong(note, vel=1.0, length=2.5):
    n = int(length * SR)
    t = np.arange(n) / SR
    f = mm.midi_hz(note)
    sig = (np.sin(2 * np.pi * f * t) + 0.6 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 3)
           + 0.35 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t * 6))
    return sig * np.exp(-t * 1.4) * (1 - np.exp(-t * 200)) * vel * 0.5


def drum(vel=1.0):
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    fr = 160 * np.exp(-t * 14) + 70
    body = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-t * 9)
    return (body + mm.noise(n) * np.exp(-t * 40) * 0.3) * vel


def festival():
    tr = mm.Track(126, 16)
    b = tr.beat
    scale = [67, 69, 72, 74, 76, 79, 81, 84]            # major pentatonic
    roots = [48, 48, 53, 55, 48, 48, 53, 43] * 2
    idx = 3
    for bar, root in enumerate(roots):
        t = bar * tr.bar
        if bar % 4 == 0:
            tr.add(gong(root - 12, 0.55), t, pan=0.0)
        tr.add(mm.upright(root, b * 0.9, 0.35), t)
        tr.add(mm.upright(root + 7, b * 0.9, 0.3), t + 2 * b)
        for e in range(8):
            tr.add(drum(0.28 if e % 4 == 0 else 0.14), t + e * b / 2, pan=-0.2 + 0.1 * (e % 3))
            tr.add(mm.shaker(0.07), t + e * b / 2 + b / 4, pan=0.4)
        tr.add(mm.rim(0.16), t + b, pan=0.1)
        tr.add(mm.rim(0.16), t + 3 * b, pan=0.1)
        for e in range(8):
            if rng.random() < 0.75:
                idx = int(np.clip(idx + rng.choice([-2, -1, 1, 1, 2]), 0, len(scale) - 1))
                tr.add(mm.marimba(scale[idx], 0.3), t + e * b / 2, pan=0.25)
        if bar % 2 == 1:
            tr.add(mm.musicbox(scale[-1] + 12, 0.12), t + 3.5 * b, pan=-0.3)
    tr.render("music_festival", cutoff=11000, room=0.15, level=0.8)


def write_wav(sig, name):
    sig = sig / max(np.max(np.abs(sig)), 1e-6) * 0.85
    pcm = (np.clip(sig, -1, 1) * 32767).astype(np.int16)
    with wave.open(f"audio/{name}.wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("wrote", f"audio/{name}.wav")


def mix(parts, length):
    out = np.zeros(int(length * SR))
    for sig, t0 in parts:
        i = int(t0 * SR)
        seg = sig[: len(out) - i]
        out[i:i + len(seg)] += seg
    return out


def jingles():
    roll = [(drum(0.3 + 0.05 * k), 0.06 * k) for k in range(10)]
    write_wav(mix([(gong(43, 1.0, 2.6), 0.62)] + roll + [(drum(1.0), 0.6)], 2.8), "jingle_festival")
    bells = [(mm.musicbox(n, 0.9), t) for n, t in [(84, 0.0), (81, 0.18), (79, 0.36), (84, 0.54), (88, 0.8), (91, 1.0)]]
    write_wav(mix(bells + [(mm.pad([64, 67, 72], 1.6, 0.25), 0.0)], 2.4), "jingle_wedding")
    fan = [(mm.flute(n, d, 0.9), t) for n, d, t in [(67, 0.16, 0.0), (72, 0.16, 0.18), (76, 0.16, 0.36), (79, 0.6, 0.54)]]
    write_wav(mix(fan + [(mm.rhodes(n, 1.0, 0.5), 0.54) for n in (60, 64, 67)] + [(drum(0.6), 0.54)], 1.8), "jingle_judges")


if __name__ == "__main__":
    os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
    festival()
    jingles()
