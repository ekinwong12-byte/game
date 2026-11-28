#!/usr/bin/env python3
"""Synthesizes the extra background music loops (no samples, free to use with the game).

    python3 tools/make_music.py   # writes audio/music_*.ogg

Each track is rendered with a tail that is wrapped onto its start, so it loops seamlessly.
The game crossfades between them by time of day (see scripts/music_director.gd):
  music_morning  - bright cafe morning: marimba, plucked guitar, shaker (96 bpm)
  chill_bistro   - the lo-fi afternoon loop (tools/make_audio.py)
  music_evening  - bossa nova: nylon guitar comping, soft flute-like lead, rim clicks (122 bpm)
  music_night    - late-night jazz ballad: rhodes, upright bass, brushes (64 bpm)
  music_title    - a gentle music-box waltz for the title screen (84 bpm, 3/4)
"""
import os
import subprocess
import wave

import numpy as np

SR = 44100


def midi_hz(n):
    return 440.0 * 2 ** ((n - 69) / 12.0)


def lowpass(x, cutoff):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    spec *= 1.0 / (1.0 + (f / cutoff) ** 4)
    return np.fft.irfft(spec, len(x))


def highpass(x, cutoff):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    spec *= 1.0 - 1.0 / (1.0 + (f / cutoff) ** 4)
    return np.fft.irfft(spec, len(x))


def adsr(n, a=0.005, d=0.6, s=0.0, rel=0.05):
    t = np.arange(n) / SR
    e = np.minimum(t / max(a, 1e-4), 1.0) * (s + (1 - s) * np.exp(-t / max(d, 1e-4)))
    tail = int(rel * SR)
    if tail and n > tail:
        e[-tail:] *= np.linspace(1, 0, tail)
    return e


# ------------------------------------------------------------------ instruments
def pluck(note, dur, vel=1.0, bright=1.0):
    """Nylon/steel guitar-like pluck: harmonics that decay faster the higher they are."""
    f = midi_hz(note)
    n = int((dur + 0.6) * SR)
    t = np.arange(n) / SR
    sig = np.zeros(n)
    for h in range(1, 9):
        if f * h > 9000:
            break
        amp = (1.0 / h ** 1.1) * (bright if h > 2 else 1.0)
        sig += amp * np.sin(2 * np.pi * f * h * t * (1 + 0.0004 * h)) * np.exp(-t * (1.6 + 1.3 * h))
    return sig * adsr(n, 0.002, 2.5, 0, 0.05) * vel


def marimba(note, vel=1.0):
    f = midi_hz(note)
    n = int(1.1 * SR)
    t = np.arange(n) / SR
    sig = np.sin(2 * np.pi * f * t) * np.exp(-t * 4.5) + 0.35 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t * 14)
    sig += 0.15 * np.sin(2 * np.pi * f * 9.2 * t) * np.exp(-t * 40)
    return sig * adsr(n, 0.001, 9, 0, 0.03) * vel


def rhodes(note, dur, vel=1.0):
    f = midi_hz(note)
    n = int((dur + 1.4) * SR)
    t = np.arange(n) / SR
    mod = np.sin(2 * np.pi * f * t) * 1.2 * np.exp(-t * 3)
    sig = np.sin(2 * np.pi * f * t + mod) + 0.25 * np.sin(2 * np.pi * f * 2 * t) * np.exp(-t * 2)
    trem = 1 + 0.12 * np.sin(2 * np.pi * 4.6 * t)
    e = adsr(n, 0.004, 1.8, 0.25, 0.4)
    e[int(dur * SR):] *= np.exp(-np.arange(n - int(dur * SR)) / SR * 5)
    return sig * e * trem * vel


def upright(note, dur, vel=1.0):
    f = midi_hz(note)
    n = int((dur + 0.3) * SR)
    t = np.arange(n) / SR
    sig = np.sin(2 * np.pi * f * t) + 0.45 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t * 6) + 0.2 * np.sin(2 * np.pi * 3 * f * t) * np.exp(-t * 10)
    thump = np.exp(-t * 40) * 0.6
    return (sig + thump * np.sin(2 * np.pi * f * 0.5 * t)) * adsr(n, 0.006, 1.2, 0.2, 0.12) * vel


def flute(note, dur, vel=1.0):
    f = midi_hz(note)
    n = int((dur + 0.25) * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.005 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t / 0.4, 0, 1)
    sig = np.sin(2 * np.pi * f * t * vib) + 0.18 * np.sin(4 * np.pi * f * t * vib) + 0.06 * np.sin(6 * np.pi * f * t)
    breath = lowpass(np.random.default_rng(note).standard_normal(n), 3000) * 0.04
    return (sig + breath) * adsr(n, 0.06, 2.0, 0.7, 0.2) * vel


def musicbox(note, vel=1.0):
    f = midi_hz(note)
    n = int(1.6 * SR)
    t = np.arange(n) / SR
    sig = np.sin(2 * np.pi * f * t) * np.exp(-t * 2.2) + 0.4 * np.sin(2 * np.pi * f * 4.02 * t) * np.exp(-t * 7)
    return sig * adsr(n, 0.001, 9, 0, 0.05) * vel


def pad(notes, dur, vel=1.0):
    n = int((dur + 1.0) * SR)
    t = np.arange(n) / SR
    sig = np.zeros(n)
    for k, note in enumerate(notes):
        f = midi_hz(note)
        for d in (-0.12, 0.0, 0.12):
            sig += np.sin(2 * np.pi * f * (1 + d / 100) * t + k)
    sig = lowpass(sig, 1800)
    return sig * adsr(n, 0.8, 9, 0.9, 0.9) * vel / len(notes)


rng = np.random.default_rng(11)


def noise(n):
    return rng.standard_normal(n)


def shaker(vel=1.0):
    n = int(0.09 * SR)
    return highpass(noise(n), 5000) * adsr(n, 0.008, 0.03, 0, 0.01) * vel


def rim(vel=1.0):
    n = int(0.08 * SR)
    t = np.arange(n) / SR
    return (np.sin(2 * np.pi * 1700 * t) * 0.6 + highpass(noise(n), 2500) * 0.5) * np.exp(-t * 70) * vel


def brush(vel=1.0, length=0.25):
    n = int(length * SR)
    return lowpass(highpass(noise(n), 1500), 7000) * adsr(n, 0.02, length * 0.6, 0, 0.05) * vel


def softkick(vel=1.0):
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    fr = 95 * np.exp(-t * 18) + 48
    return np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-t * 11) * vel


# ------------------------------------------------------------------ track engine
class Track:
    def __init__(self, bpm, bars, beats_per_bar=4):
        self.beat = 60.0 / bpm
        self.bar = beats_per_bar * self.beat
        self.length = bars * self.bar
        self.n = int(self.length * SR)
        self.tail = int(3.0 * SR)
        self.L = np.zeros(self.n + self.tail)
        self.R = np.zeros(self.n + self.tail)

    def add(self, sig, t0, pan=0.0, gain=1.0):
        i0 = int(round(t0 * SR)) % self.n
        sig = sig[: self.n + self.tail - i0] * gain
        self.L[i0:i0 + len(sig)] += sig * np.sqrt(0.5 * (1 - pan))
        self.R[i0:i0 + len(sig)] += sig * np.sqrt(0.5 * (1 + pan))

    def render(self, name, cutoff=9000, room=0.18, level=0.78):
        L, R = self.L, self.R
        # small "room": a few diffuse early reflections
        for delay, g, p in ((0.023, 0.5, -1), (0.037, 0.42, 1), (0.061, 0.3, -1), (0.089, 0.22, 1)):
            d = int(delay * SR)
            if p < 0:
                L[d:] += R[:-d] * g * room * 2
            else:
                R[d:] += L[:-d] * g * room * 2
        for ch in (L, R):
            ch[: self.tail] += ch[self.n:self.n + self.tail]
        mix = np.stack([lowpass(L[: self.n], cutoff), lowpass(R[: self.n], cutoff)])
        mix = np.tanh(mix * 1.4) / 1.4
        mix *= level / np.max(np.abs(mix))
        write_ogg(mix, name)


def write_ogg(stereo, name):
    os.makedirs("audio", exist_ok=True)
    wav = f"audio/{name}.wav"
    pcm = (np.clip(stereo, -1, 1).T * 32767).astype(np.int16)
    with wave.open(wav, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "4",
                    f"audio/{name}.ogg"], check=True)
    os.remove(wav)
    print("wrote", f"audio/{name}.ogg")


def walk(scale, idx, steps):
    return int(np.clip(idx + rng.choice(steps), 0, len(scale) - 1))


# ------------------------------------------------------------------ morning cafe
def morning():
    tr = Track(96, 32)
    b = tr.beat
    prog = [(48, [60, 64, 67, 71]), (45, [60, 64, 67, 69]), (41, [60, 65, 69, 72]), (43, [59, 62, 65, 67])] * 2 + \
           [(41, [57, 60, 64, 65]), (40, [55, 59, 62, 64]), (38, [57, 60, 62, 65]), (43, [55, 59, 62, 65])] + \
           [(48, [60, 64, 67, 71]), (45, [60, 64, 67, 69]), (41, [60, 65, 69, 72]), (43, [59, 62, 65, 67])]
    prog = prog * 2
    scale = [72, 74, 76, 79, 81, 84, 86]
    idx = 2
    for bar, (root, chord) in enumerate(prog):
        t = bar * tr.bar
        # guitar: arpeggiated eighths
        pattern = [0, 2, 1, 3, 2, 1, 3, 2]
        for e in range(8):
            tr.add(pluck(chord[pattern[e]], b * 0.9, 0.22 if e % 2 == 0 else 0.16, 0.8), t + e * b / 2, pan=-0.3)
        tr.add(upright(root, b * 1.6, 0.35), t)
        tr.add(upright(root + 7, b * 0.9, 0.25), t + 2 * b)
        for e in range(8):
            tr.add(shaker(0.05 if e % 2 else 0.08), t + e * b / 2, pan=0.4)
        if bar % 8 != 7:
            tr.add(softkick(0.32), t)
            tr.add(softkick(0.22), t + 2.5 * b)
        tr.add(rim(0.12), t + b, pan=0.1)
        tr.add(rim(0.12), t + 3 * b, pan=0.1)
        # marimba melody in 2-bar phrases
        if bar % 4 != 3:
            for pos in [[0, 1, 1.5, 3], [0.5, 2, 2.5], [0, 1.5, 2, 3.5]][bar % 3]:
                idx = walk(scale, idx, [-2, -1, 0, 1, 1, 2])
                tr.add(marimba(scale[idx], 0.26), t + pos * b, pan=0.2)
    tr.render("music_morning", cutoff=10000, room=0.12)


# ------------------------------------------------------------------ bossa nova evening
def evening():
    tr = Track(122, 32)
    b = tr.beat
    prog = [(41, [57, 60, 64, 67]), (41, [57, 60, 64, 67]), (43, [55, 59, 62, 65]), (43, [55, 59, 62, 65]),
            (45, [55, 60, 64, 67]), (38, [57, 60, 62, 65]), (43, [55, 58, 62, 65]), (36, [55, 59, 62, 64])] * 4
    clave = [0, 1.5, 3, 4.5, 6, 7.5 - 4, 5, 6.5]  # comping hits across two bars (in beats)
    scale = [69, 72, 74, 76, 79, 81, 84]
    idx = 3
    for bar, (root, chord) in enumerate(prog):
        t = bar * tr.bar
        # bossa bass: root on 1, fifth on 3 (with the anticipation)
        tr.add(upright(root, b * 1.4, 0.42), t)
        tr.add(upright(root + 7, b * 0.9, 0.32), t + 1.5 * b)
        tr.add(upright(root, b * 0.9, 0.3), t + 2 * b)
        tr.add(upright(root + 7, b * 0.9, 0.3), t + 3.5 * b)
        # nylon guitar: syncopated chord stabs
        hits = [0, 1.5, 3] if bar % 2 == 0 else [0.5, 2, 3.5]
        for h in hits:
            for k, note in enumerate(chord):
                tr.add(pluck(note, b * 0.7, 0.12, 0.6), t + h * b + k * 0.012, pan=-0.25)
        for e in range(8):
            tr.add(shaker(0.045 if e % 2 else 0.07), t + e * b / 2, pan=0.35)
        tr.add(rim(0.16), t + [0, 1.5, 3][bar % 3] * b, pan=0.15)
        tr.add(rim(0.12), t + 2.5 * b, pan=0.15)
        tr.add(softkick(0.25), t)
        tr.add(softkick(0.18), t + 2 * b)
        # flute-like lead: long notes, phrase every two bars
        if bar % 2 == 0 and bar % 8 != 6:
            for pos, d in [(0, 1.5), (1.5, 1), (2.5, 1.5)]:
                idx = walk(scale, idx, [-2, -1, -1, 0, 1, 2])
                tr.add(flute(scale[idx], d * b, 0.16), t + pos * b, pan=0.2)
    tr.render("music_evening", cutoff=8500, room=0.2)


# ------------------------------------------------------------------ late-night jazz
def night():
    tr = Track(64, 24)
    b = tr.beat
    prog = [(38, [53, 57, 60, 64]), (43, [53, 59, 62, 64]), (36, [52, 55, 59, 62]), (45, [55, 60, 61, 64]),
            (38, [53, 57, 60, 64]), (43, [53, 59, 62, 64]), (40, [55, 59, 62, 64]), (45, [55, 58, 61, 64])] * 3
    scale = [62, 64, 65, 67, 69, 72, 74, 76]
    idx = 4
    for bar, (root, chord) in enumerate(prog):
        t = bar * tr.bar
        for k, note in enumerate(chord):
            tr.add(rhodes(note, b * 3.2, 0.13), t + k * 0.025, pan=-0.2 + 0.13 * k)
        tr.add(pad([n + 12 for n in chord[:3]], tr.bar, 0.05), t)
        # walking bass
        walkline = [root, root + 4, root + 7, root + (10 if bar % 2 else 9)]
        for q in range(4):
            tr.add(upright(walkline[q] - 12 if walkline[q] > 47 else walkline[q], b * 0.95, 0.36), t + q * b)
        # brushes: swish on every beat, tap on 2 and 4
        for q in range(4):
            tr.add(brush(0.05, b * 0.9), t + q * b, pan=0.3)
        tr.add(rim(0.06), t + b, pan=0.25)
        tr.add(rim(0.06), t + 3 * b, pan=0.25)
        # sparse melody
        if bar % 2 == 1:
            for pos in [0.5, 1.5, 2.66]:
                idx = walk(scale, idx, [-2, -1, 0, 1, 2])
                tr.add(rhodes(scale[idx] + 12, b * 0.8, 0.08), t + pos * b, pan=0.25)
    tr.render("music_night", cutoff=6500, room=0.28, level=0.7)


# ------------------------------------------------------------------ title waltz
def title():
    tr = Track(84, 24, beats_per_bar=3)
    b = tr.beat
    prog = [(48, [60, 64, 67]), (45, [60, 64, 69]), (41, [60, 65, 69]), (43, [59, 62, 67])] * 6
    melody = [76, 74, 72, 74, 76, 76, 76, 74, 74, 74, 76, 79, 79, 76, 74, 72, 74, 76, 76, 76, 74, 74, 76, 74, 72]
    m = 0
    for bar, (root, chord) in enumerate(prog):
        t = bar * tr.bar
        tr.add(upright(root, b * 1.5, 0.3), t)
        for q in (1, 2):
            for k, note in enumerate(chord):
                tr.add(pluck(note, b * 0.6, 0.07, 0.5), t + q * b + k * 0.01, pan=-0.2)
        tr.add(pad([n + 12 for n in chord], tr.bar, 0.035), t)
        for q in range(3):
            if (bar + q) % 2 == 0 or q == 0:
                tr.add(musicbox(melody[m % len(melody)] + (0 if bar < 12 else 12), 0.2), t + q * b, pan=0.15)
                m += 1
    tr.render("music_title", cutoff=9000, room=0.3, level=0.65)


if __name__ == "__main__":
    morning()
    evening()
    night()
    title()
