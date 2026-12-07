#!/usr/bin/env python3
"""Synthesizes every sound effect and music loop for Pawprint Isle (no samples: all original).

    python3 tools/make_audio.py      # writes assets/audio/*.ogg (needs numpy and ffmpeg)

Music (seamless loops, crossfaded by the game):
  music_day    "Sunny Paws"   - marimba melody, plucky bass, soft pad, shaker (100 bpm)
  music_night  "Starry Pond"  - music box arpeggios over a warm pad (70 bpm)
  music_home   "Cozy Corner"  - mellow electric-piano chords and a lazy bell tune (84 bpm)
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(7)


def hz(n):
    return 440.0 * 2 ** ((n - 69) / 12.0)


def t_of(dur):
    return np.arange(int(SR * dur)) / SR


def env(n, a=0.005, decay=6.0):
    t = np.arange(n) / SR
    e = np.exp(-t * decay)
    att = int(SR * a)
    if att > 0:
        e[:att] *= np.linspace(0, 1, att)
    return e


def lowpass(x, cutoff):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    spec *= 1.0 / (1.0 + (f / cutoff) ** 4)
    return np.fft.irfft(spec, len(x))


def highpass(x, cutoff):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    spec *= 1.0 - 1.0 / (1.0 + (f / max(cutoff, 1)) ** 4)
    return np.fft.irfft(spec, len(x))


# ---------------------------------------------------------------------------------------------
# Instruments
# ---------------------------------------------------------------------------------------------

def marimba(f, dur=0.6):
    t = t_of(dur)
    x = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 4.0 * t) * np.exp(-t * 18)
    x += 0.12 * np.sin(2 * np.pi * f * 10.0 * t) * np.exp(-t * 40)
    return x * env(len(t), 0.002, 7.0)


def music_box(f, dur=1.2):
    t = t_of(dur)
    x = np.sin(2 * np.pi * f * t) + 0.45 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 5)
    x += 0.2 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t * 9)
    return x * env(len(t), 0.001, 3.2)


def epiano(f, dur=1.6):
    t = t_of(dur)
    mod = np.sin(2 * np.pi * f * t) * 1.2 * np.exp(-t * 3)
    x = np.sin(2 * np.pi * f * t + mod) + 0.3 * np.sin(2 * np.pi * f * 2 * t) * np.exp(-t * 4)
    return x * env(len(t), 0.004, 2.0)


def pluck_bass(f, dur=0.5):
    t = t_of(dur)
    ph = (f * t) % 1.0
    tri = 2 * np.abs(2 * ph - 1) - 1
    x = 0.7 * tri + 0.5 * np.sin(2 * np.pi * f * t)
    return lowpass(x * env(len(t), 0.003, 5.0), 900)


def pad(freqs, dur):
    t = t_of(dur)
    x = np.zeros(len(t))
    for f in freqs:
        for det in (-0.25, 0.25):
            ph = ((f + det) * t) % 1.0
            x += (2 * np.abs(2 * ph - 1) - 1) * 0.5
    e = np.minimum(1.0, t / 0.4) * np.minimum(1.0, (dur - t) / 0.5)
    return lowpass(x * np.clip(e, 0, 1), 1400) / max(1, len(freqs))


def shaker(dur=0.08):
    n = int(SR * dur)
    return highpass(rng.standard_normal(n), 5000) * env(n, 0.002, 45.0) * 0.5


def add(buf, start_s, snd, gain=1.0):
    i = int(start_s * SR)
    if i >= len(buf):
        return
    j = min(len(buf), i + len(snd))
    buf[i:j] += snd[: j - i] * gain


# ---------------------------------------------------------------------------------------------
# Music
# ---------------------------------------------------------------------------------------------

C4 = 60
CHORDS_DAY = [  # C - Am - F - G, twice, then F - G - Em - Am - F - G - C - C
    [60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62],
    [60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62],
    [53, 57, 60], [55, 59, 62], [52, 55, 59], [57, 60, 64],
    [53, 57, 60], [55, 59, 62], [60, 64, 67], [60, 64, 67],
]
# Melody: one list per bar of (beat, midi, length in beats). Pentatonic, bouncy.
MELODY_DAY = [
    [(0, 76, 1), (1, 79, 0.5), (1.5, 76, 0.5), (2, 74, 1), (3, 72, 1)],
    [(0, 72, 0.5), (0.5, 74, 0.5), (1, 76, 1), (2, 72, 2)],
    [(0, 69, 1), (1, 72, 0.5), (1.5, 74, 0.5), (2, 77, 1), (3, 76, 1)],
    [(0, 74, 1.5), (1.5, 72, 0.5), (2, 74, 2)],
    [(0, 76, 1), (1, 79, 0.5), (1.5, 81, 0.5), (2, 79, 1), (3, 76, 1)],
    [(0, 72, 0.5), (0.5, 74, 0.5), (1, 76, 0.5), (1.5, 79, 0.5), (2, 81, 2)],
    [(0, 79, 1), (1, 77, 0.5), (1.5, 76, 0.5), (2, 74, 1), (3, 72, 1)],
    [(0, 74, 1), (1, 76, 1), (2, 79, 2)],
    [(0, 81, 1), (1, 79, 1), (2, 77, 1), (3, 76, 1)],
    [(0, 74, 1), (1, 76, 0.5), (1.5, 74, 0.5), (2, 71, 2)],
    [(0, 76, 1), (1, 74, 1), (2, 71, 1), (3, 67, 1)],
    [(0, 69, 1.5), (1.5, 72, 0.5), (2, 76, 2)],
    [(0, 77, 1), (1, 76, 0.5), (1.5, 74, 0.5), (2, 72, 1), (3, 69, 1)],
    [(0, 71, 0.5), (0.5, 72, 0.5), (1, 74, 1), (2, 79, 1), (3, 74, 1)],
    [(0, 76, 1), (1, 74, 0.5), (1.5, 72, 0.5), (2, 72, 2)],
    [(0, 67, 0.5), (0.5, 69, 0.5), (1, 72, 0.5), (1.5, 74, 0.5), (2, 72, 2)],
]


def render_loop(total_s, build, tail_s=2.0):
    buf = np.zeros(int(SR * (total_s + tail_s)))
    build(buf)
    n = int(SR * total_s)
    out = buf[:n].copy()
    out[: len(buf) - n] += buf[n:]       # wrap the ringing tail onto the start: seamless loop
    return out


def song_day():
    bpm = 100
    beat = 60.0 / bpm
    bars = len(CHORDS_DAY)

    def build(buf):
        for b in range(bars):
            t0 = b * 4 * beat
            ch = CHORDS_DAY[b]
            add(buf, t0, pad([hz(n) for n in ch], 4 * beat), 0.10)
            root = ch[0] - 12
            for k, (bt, n) in enumerate([(0, root), (1.5, root + 7), (2, root + 12), (3, root + 7)]):
                add(buf, t0 + bt * beat, pluck_bass(hz(n), 0.45), 0.30)
            for k in range(8):
                add(buf, t0 + k * 0.5 * beat, shaker(), 0.09 if k % 2 else 0.05)
            for k in range(4):
                add(buf, t0 + (k + 0.5) * beat, marimba(hz(ch[k % 3] + 12), 0.3), 0.08)
            for bt, n, ln in MELODY_DAY[b]:
                add(buf, t0 + bt * beat, marimba(hz(n), max(0.35, ln * beat * 1.2)), 0.30)
    return render_loop(bars * 4 * beat, build)


def song_night():
    bpm = 70
    beat = 60.0 / bpm
    chords = [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62],
              [57, 60, 64], [53, 57, 60], [52, 55, 59], [55, 59, 62]]
    tune = [76, 79, 81, 79, 76, 74, 72, 74]

    def build(buf):
        for b, ch in enumerate(chords * 2):
            t0 = b * 4 * beat
            add(buf, t0, pad([hz(n - 12) for n in ch], 4 * beat), 0.16)
            arp = [ch[0] + 12, ch[1] + 12, ch[2] + 12, ch[1] + 12]
            for k in range(8):
                add(buf, t0 + k * 0.5 * beat, music_box(hz(arp[k % 4] + (12 if k == 6 else 0)), 1.0), 0.11)
            if b % 2 == 0:
                add(buf, t0 + 0.0, music_box(hz(tune[(b // 2) % 8] + 12), 2.0), 0.16)
                add(buf, t0 + 2 * beat, music_box(hz(tune[(b // 2 + 3) % 8] + 12), 2.0), 0.12)
            add(buf, t0, pluck_bass(hz(ch[0] - 12), 1.2), 0.2)
    return render_loop(16 * 4 * beat, build, 3.0)


def song_home():
    bpm = 84
    beat = 60.0 / bpm
    chords = [[65, 69, 72, 76], [64, 67, 71, 74], [62, 65, 69, 72], [60, 64, 67, 71]]
    bell = [[(0, 81), (1.5, 79), (2.5, 77)], [(0, 79), (2, 76)], [(0, 77), (1, 76), (2, 74), (3, 72)], [(0, 74), (2, 76)]]

    def build(buf):
        for b in range(16):
            ch = chords[b % 4]
            t0 = b * 4 * beat
            for k, off in enumerate([0, 1.5, 2.5]):
                for n in ch:
                    add(buf, t0 + off * beat, epiano(hz(n - 12), 1.4), 0.07 if k else 0.09)
            add(buf, t0, pluck_bass(hz(ch[0] - 24), 0.9), 0.32)
            add(buf, t0 + 2 * beat, pluck_bass(hz(ch[0] - 17), 0.6), 0.22)
            for k in range(4):
                add(buf, t0 + (k + 0.5) * beat, shaker(0.05), 0.04)
            if b >= 4:
                for bt, n in bell[b % 4]:
                    add(buf, t0 + bt * beat + (0.04 if b % 2 else 0.0), music_box(hz(n), 1.4), 0.12)
    return render_loop(16 * 4 * beat, build, 2.5)


# ---------------------------------------------------------------------------------------------
# Sound effects
# ---------------------------------------------------------------------------------------------

def noise(dur):
    return rng.standard_normal(int(SR * dur))


def sweep(f0, f1, dur, decay=8.0, shape="sin"):
    t = t_of(dur)
    f = np.geomspace(f0, f1, len(t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) if shape == "sin" else np.sign(np.sin(ph)) * 0.5
    return x * env(len(t), 0.003, decay)


def seq(notes, step, inst, gain=1.0, tail=0.6):
    buf = np.zeros(int(SR * (step * len(notes) + tail)))
    for i, n in enumerate(notes):
        if n is not None:
            add(buf, i * step, inst(hz(n)), gain)
    return buf


def sfx():
    s = {}
    s["step_grass"] = lowpass(noise(0.09), 1800) * env(int(SR * 0.09), 0.004, 40) * 0.5
    s["step_sand"] = highpass(lowpass(noise(0.11), 4000), 800) * env(int(SR * 0.11), 0.01, 30) * 0.45
    s["step_wood"] = (lowpass(noise(0.06), 900) * 0.5 + sweep(180, 120, 0.06, 40)) * env(int(SR * 0.06), 0.002, 50)
    rust = noise(0.6)
    rust = highpass(lowpass(rust, 6000), 1500) * (0.5 + 0.5 * np.sin(2 * np.pi * 14 * t_of(0.6)) ** 2)
    s["rustle"] = rust * env(len(rust), 0.02, 4.5) * 0.6
    s["pop"] = sweep(500, 900, 0.12, 25) * 0.6
    s["pickup"] = seq([79, 84], 0.07, lambda f: marimba(f, 0.35), 0.6, 0.35)
    sw = noise(0.3)
    s["swoosh"] = highpass(lowpass(sw, 3000), 400) * np.sin(np.linspace(0, np.pi, len(sw))) ** 2 * 0.6
    s["catch"] = seq([72, 76, 79, 84, None, 84], 0.09, lambda f: marimba(f, 0.6), 0.5, 0.8)
    s["cast"] = np.concatenate([s["swoosh"] * 0.7, np.zeros(int(SR * 0.1))])
    s["plip"] = sweep(900, 1400, 0.07, 40) * 0.4
    spl = noise(0.5)
    s["splash"] = lowpass(spl, 2500) * env(len(spl), 0.005, 8) * 0.7 + np.pad(sweep(300, 120, 0.2, 15) * 0.4, (0, int(SR * 0.3)))[: len(spl)]
    s["plop"] = sweep(600, 200, 0.15, 20) * 0.5
    s["coin"] = seq([88, 93], 0.06, lambda f: music_box(f, 0.5), 0.5, 0.5)
    s["click"] = sweep(1200, 900, 0.04, 80) * 0.35
    s["open"] = seq([72, 79], 0.06, lambda f: marimba(f, 0.3), 0.45, 0.3)
    s["close"] = seq([79, 72], 0.06, lambda f: marimba(f, 0.3), 0.4, 0.3)
    s["chime"] = seq([84, 88], 0.08, lambda f: music_box(f, 0.6), 0.35, 0.6)
    knock = lowpass(noise(0.35), 600) * env(int(SR * 0.35), 0.01, 10) * 0.6
    s["door"] = knock + np.pad(sweep(220, 160, 0.15, 25) * 0.5, (0, len(knock)))[: len(knock)]
    s["blip"] = sweep(700, 760, 0.05, 30) * 0.3
    s["tap"] = (sweep(1800, 1500, 0.05, 60) + lowpass(noise(0.05), 3000) * 0.3) * 0.5
    s["place"] = (sweep(160, 110, 0.12, 25) + lowpass(noise(0.12), 800) * 0.4) * 0.7
    s["fanfare"] = seq([67, 72, 76, 79, 84, None, 79, 84], 0.11, lambda f: marimba(f, 0.7), 0.45, 1.0)
    s["error"] = seq([64, 60], 0.1, lambda f: marimba(f, 0.3), 0.4, 0.3)
    return s


# ---------------------------------------------------------------------------------------------

def write_ogg(name, x, quality=4):
    x = np.asarray(x, dtype=np.float64)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * (0.85 if name.startswith("music") else 0.9)
    pcm = (x * 32767).astype("<i2")
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        path = tmp.name
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    out = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", str(quality), out], check=True)
    os.remove(path)
    print("wrote", out, os.path.getsize(out) // 1024, "KB")


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, x in sfx().items():
        write_ogg(name, x)
    write_ogg("music_day", song_day(), 3)
    write_ogg("music_night", song_night(), 3)
    write_ogg("music_home", song_home(), 3)


if __name__ == "__main__":
    main()
