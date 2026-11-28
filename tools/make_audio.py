#!/usr/bin/env python3
"""Synthesizes all of the game's audio: the lo-fi background loop and the sound effects.

Everything is generated from scratch (no samples), so the audio is free to use
with the game. Requires numpy; ffmpeg converts the WAVs to Ogg Vorbis.

    python3 tools/make_audio.py   # writes audio/*.ogg
"""
import os
import subprocess
import wave

import numpy as np

SR = 44100
BPM = 76.0
BEAT = 60.0 / BPM
BAR = 4 * BEAT
SWING = 0.58  # off-beat eighth notes land at 58% of the beat
rng = np.random.default_rng(7)


def midi_hz(n):
    return 440.0 * 2 ** ((n - 69) / 12.0)


def swung(beat_pos):
    whole = np.floor(beat_pos)
    frac = beat_pos - whole
    return whole + (SWING if abs(frac - 0.5) < 1e-6 else frac)


# ---------------------------------------------------------------- harmony
# Two 8-bar sections (A: ii-V-I-vi twice, B: IV-iii-ii-V turnaround), played twice.
A = [("Dm9", 38, [53, 57, 60, 64]), ("G13", 43, [53, 59, 64, 69]),
     ("Cmaj9", 36, [52, 55, 59, 62]), ("Am9", 45, [55, 60, 64, 71])]
B = [("Fmaj9", 41, [57, 60, 64, 67]), ("Em7", 40, [55, 59, 62, 64]),
     ("Dm9", 38, [53, 57, 60, 64]), ("G7sus", 43, [53, 57, 60, 65])]
PROG = (A + A + B + A) * 2  # 32 bars
N_BARS = len(PROG)
LENGTH = N_BARS * BAR
N = int(LENGTH * SR)
TAIL = int(3.0 * SR)  # rendered past the end, then wrapped to the start for a seamless loop

L = np.zeros(N + TAIL)
R = np.zeros(N + TAIL)


def add(sig, t0, pan=0.0, gain=1.0):
    i0 = int(round(t0 * SR))
    if i0 >= N + TAIL:
        return
    sig = sig[: N + TAIL - i0] * gain
    L[i0:i0 + len(sig)] += sig * np.sqrt(0.5 * (1 - pan))
    R[i0:i0 + len(sig)] += sig * np.sqrt(0.5 * (1 + pan))


def env(n, attack=0.008, decay=1.0):
    t = np.arange(n) / SR
    a = np.clip(t / attack, 0, 1)
    return a * np.exp(-t * decay)


def rhodes(note, dur, vel=1.0):
    f = midi_hz(note)
    n = int((dur + 1.2) * SR)
    t = np.arange(n) / SR
    tone = (np.sin(2 * np.pi * f * t)
            + 0.25 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t * 3.0)
            + 0.06 * np.sin(2 * np.pi * 7.02 * f * t) * np.exp(-t * 9.0))  # bark of the tine
    tone *= 1 + 0.12 * np.sin(2 * np.pi * 4.2 * t)  # gentle tremolo
    e = env(n, 0.006, 0.9)
    release = np.clip((dur + 1.2 - t) / 1.2, 0, 1)
    return tone * e * release * vel


def bell(note, vel=1.0):
    f = midi_hz(note)
    n = int(2.2 * SR)
    t = np.arange(n) / SR
    tone = (np.sin(2 * np.pi * f * t)
            + 0.35 * np.sin(2 * np.pi * 2.0 * f * t) * np.exp(-t * 4)
            + 0.12 * np.sin(2 * np.pi * 3.01 * f * t) * np.exp(-t * 7))
    return tone * env(n, 0.004, 2.6) * vel


def bass(note, dur, vel=1.0):
    f = midi_hz(note)
    n = int((dur + 0.15) * SR)
    t = np.arange(n) / SR
    tone = np.sin(2 * np.pi * f * t) + 0.18 * np.sin(2 * np.pi * 2 * f * t)
    rel = np.clip((dur + 0.15 - t) / 0.15, 0, 1)
    return np.tanh(1.4 * tone) * env(n, 0.012, 0.6) * rel * vel


def kick(vel=1.0):
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    freq = 45 + 75 * np.exp(-t * 30)
    phase = 2 * np.pi * np.cumsum(freq) / SR
    return np.sin(phase) * np.exp(-t * 9) * vel


def lowpass(x, cutoff):
    spec = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1 / SR)
    spec *= 1 / np.sqrt(1 + (freqs / cutoff) ** 4)
    return np.fft.irfft(spec, len(x))


def highpass(x, cutoff):
    spec = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1 / SR)
    spec *= 1 / np.sqrt(1 + (cutoff / np.maximum(freqs, 1e-3)) ** 4)
    return np.fft.irfft(spec, len(x))


def snare(vel=1.0):
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    noise = lowpass(rng.standard_normal(n), 3500) * np.exp(-t * 16)
    body = np.sin(2 * np.pi * 185 * t) * np.exp(-t * 25)
    return (0.7 * noise + 0.5 * body) * vel


def hat(vel=1.0, length=0.06):
    n = int(length * SR)
    t = np.arange(n) / SR
    return highpass(rng.standard_normal(n), 7000) * np.exp(-t * 60) * vel


# ------------------------------------------------------------------ score
# pentatonic melody: a seeded random walk shaped into 2-bar call-and-response phrases
SCALE = [67, 69, 72, 74, 76, 79, 81]
RHYTHMS = [[0, 1.5, 2.5], [0.5, 1, 2], [0, 0.5, 1.5, 3], [1, 2.5], [0, 2, 2.5, 3.5]]
idx = 3

for bar, (_, root, voicing) in enumerate(PROG):
    t_bar = bar * BAR
    # chords: soft strum on beat 1, lighter stab on the swung "and" of 3
    for k, note in enumerate(voicing):
        add(rhodes(note, BEAT * 2.4, 0.16 + 0.02 * k), t_bar + k * 0.018, pan=-0.25 + 0.17 * k)
        add(rhodes(note + (12 if k == 3 else 0), BEAT * 1.1, 0.07), t_bar + swung(2.5) * BEAT + k * 0.012,
            pan=0.25 - 0.17 * k)
    # bass: root on 1, fifth/octave pickup
    add(bass(root, BEAT * 1.7, 0.42), t_bar)
    add(bass(root + (7 if bar % 2 == 0 else 12), BEAT * 0.8, 0.3), t_bar + swung(2.5) * BEAT)
    add(bass(root, BEAT * 0.6, 0.26), t_bar + 3.5 * BEAT)
    # drums (drop the kick on the last bar of each 8 for a little breath)
    fill = bar % 8 == 7
    if not fill:
        add(kick(0.55), t_bar)
        add(kick(0.42), t_bar + swung(2.5) * BEAT)
    add(snare(0.24), t_bar + BEAT, pan=0.05)
    add(snare(0.26 if not fill else 0.18), t_bar + 3 * BEAT, pan=0.05)
    for e8 in range(8):
        pos = swung(e8 * 0.5)
        add(hat(0.06 if e8 % 2 == 0 else 0.035), t_bar + pos * BEAT, pan=0.35)
    # melody: phrases on even bars, answers on odd bars, rest on every 4th bar
    if bar % 4 != 3 and bar >= 2:
        rhythm = RHYTHMS[rng.integers(len(RHYTHMS))]
        for pos in rhythm:
            idx = int(np.clip(idx + rng.choice([-2, -1, -1, 0, 1, 1, 2]), 0, len(SCALE) - 1))
            add(bell(SCALE[idx], 0.13), t_bar + swung(pos) * BEAT, pan=0.15)

# vinyl: soft hiss and sparse crackle
hiss = lowpass(rng.standard_normal(N + TAIL), 5000) * 0.004
clicks = np.zeros(N + TAIL)
pos = rng.integers(0, N + TAIL, size=int(LENGTH * 6))
clicks[pos] = rng.uniform(-0.25, 0.25, size=len(pos))
crackle = highpass(clicks, 2000) * 0.35
L += hiss + crackle
R += np.roll(hiss, 997) + crackle

# wrap the tail onto the start so the loop is seamless
for ch in (L, R):
    ch[:TAIL] += ch[N:N + TAIL]
L, R = L[:N], R[:N]

# master: warm low-pass, gentle saturation, normalise
mix = np.stack([lowpass(L, 7500), lowpass(R, 7500)])
mix = np.tanh(mix * 1.6) / 1.6
mix *= 0.8 / np.max(np.abs(mix))


def write_ogg(stereo, name):
    os.makedirs("audio", exist_ok=True)
    wav = f"audio/{name}.wav"
    pcm = (np.clip(stereo, -1, 1).T * 32767).astype(np.int16)
    with wave.open(wav, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "5",
                    f"audio/{name}.ogg"], check=True)
    os.remove(wav)


write_ogg(mix, "chill_bistro")

# coin chime: two quick bell notes
coin = np.zeros(int(0.9 * SR))
for i, n in enumerate([84, 91]):
    b = bell(n, 0.5)[: len(coin) - int(i * 0.07 * SR)]
    coin[int(i * 0.07 * SR):int(i * 0.07 * SR) + len(b)] += b
coin *= 0.7 / np.max(np.abs(coin))
write_ogg(np.stack([coin, coin]), "coin")


# ------------------------------------------------------------ sound effects
def mono(sig, name, peak=0.7):
    sig = sig / max(1e-9, np.max(np.abs(sig))) * peak
    write_ogg(np.stack([sig, sig]), name)


def tone(freq, length, decay, harmonics=((1, 1.0),)):
    t = np.arange(int(length * SR)) / SR
    out = sum(a * np.sin(2 * np.pi * freq * h * t) for h, a in harmonics)
    return out * env(len(t), 0.002, decay)


# soft UI click: short filtered tick + tiny pitched blip
n = int(0.06 * SR)
click = highpass(rng.standard_normal(n), 1500) * np.exp(-np.arange(n) / SR * 120) * 0.4
click += tone(1400, 0.06, 70)
mono(click, "click", 0.5)

# door bell: two bright bell strikes (ding-dong)
bell_fx = np.zeros(int(1.6 * SR))
for i, f in enumerate([1318.5, 1046.5]):
    b = tone(f, 1.2, 3.2, ((1, 1.0), (2.76, 0.35), (5.4, 0.12)))
    o = int(i * 0.28 * SR)
    bell_fx[o:o + len(b)] += b
mono(bell_fx, "bell", 0.6)

# plate clink: inharmonic ceramic partials
plate_fx = tone(2100, 0.5, 14, ((1, 1.0), (1.73, 0.6), (2.41, 0.4), (3.9, 0.2)))
plate_fx += highpass(rng.standard_normal(len(plate_fx)), 4000) * np.exp(-np.arange(len(plate_fx)) / SR * 80) * 0.3
mono(plate_fx, "plate", 0.5)

# angry grumble: falling, slightly buzzy "hmph"
t = np.arange(int(0.55 * SR)) / SR
f = 220 * np.exp(-t * 1.6)
ph = 2 * np.pi * np.cumsum(f) / SR
angry = (np.sin(ph) + 0.4 * np.sin(2 * ph) + 0.2 * np.sign(np.sin(ph))) * env(len(t), 0.02, 5)
mono(lowpass(angry, 1800), "angry", 0.6)

# cash register for closing time: bell + drawer rattle
reg = np.zeros(int(1.3 * SR))
b = tone(2637, 1.1, 4.5, ((1, 1.0), (2.0, 0.3), (3.0, 0.15)))
reg[int(0.12 * SR):int(0.12 * SR) + len(b)] += b
rattle_n = int(0.22 * SR)
rattle = highpass(rng.standard_normal(rattle_n), 900) * np.exp(-np.arange(rattle_n) / SR * 18) * 0.5
reg[:rattle_n] += rattle
mono(reg, "register", 0.6)

# kitchen sizzle: seamless 4 s loop of crackly filtered noise
n = 4 * SR
base = highpass(lowpass(rng.standard_normal(n), 9000), 2500) * 0.25
pops = np.zeros(n)
idx_p = rng.integers(0, n, size=900)
pops[idx_p] = rng.uniform(-1, 1, size=len(idx_p))
pops = highpass(pops, 3000)  # FFT filtering is circular, so the loop stays seamless
wobble = 1 + 0.25 * np.sin(2 * np.pi * 0.5 * np.arange(n) / SR)
mono((base + pops * 0.6) * wobble, "sizzle", 0.5)

# ------------------------------------------------------------ ambience loops
def loop_ogg(sig, name, peak=0.6):
    mono(sig, name, peak)


# rain: dense filtered noise with soft droplet ticks (circular filtering keeps it seamless)
n = 6 * SR
rain = lowpass(highpass(rng.standard_normal(n), 400), 6000) * 0.6
drops = np.zeros(n)
di = rng.integers(0, n, size=2500)
drops[di] = rng.uniform(-1, 1, size=len(di))
rain += highpass(drops, 2500) * 0.5
loop_ogg(rain * (1 + 0.15 * np.sin(2 * np.pi * np.arange(n) / n * 3)), "rain", 0.55)

# thunder: low rumbling noise with a crack at the start
n = int(4.5 * SR)
t = np.arange(n) / SR
rumble = lowpass(rng.standard_normal(n), 160) * (np.exp(-t * 0.9) * (1 + 0.6 * np.sin(t * 7)))
crack = highpass(rng.standard_normal(n), 900) * np.exp(-t * 14) * 0.5
mono(rumble * 2.5 + crack, "thunder", 0.8)

# birdsong: chirps made of quick frequency sweeps, scattered over an 8 s loop
n = 8 * SR
birds = np.zeros(n)
for _ in range(26):
    start = rng.integers(0, n - SR)
    f0 = rng.uniform(2600, 4200)
    for k in range(rng.integers(2, 5)):
        ln = int(rng.uniform(0.05, 0.11) * SR)
        tt = np.arange(ln) / SR
        sweep = f0 * (1 + rng.uniform(-0.35, 0.35) * tt / tt[-1])
        ph = 2 * np.pi * np.cumsum(sweep) / SR
        chirp = np.sin(ph) * np.sin(np.pi * tt / tt[-1]) ** 2
        o = start + int(k * 0.13 * SR)
        birds[o:o + ln] += chirp * rng.uniform(0.3, 1.0)
loop_ogg(birds, "birds", 0.4)

# crickets: pulsed high tones, two insects slightly out of step
n = 6 * SR
t = np.arange(n) / SR
crickets = np.zeros(n)
for f, rate, ph0 in [(4400, 2.1, 0.0), (4900, 2.6, 1.3)]:
    pulse = (np.sin(2 * np.pi * rate * t + ph0) > 0.3) * (np.sin(2 * np.pi * 30 * t) > 0)
    crickets += np.sin(2 * np.pi * f * t) * lowpass(pulse.astype(float), 400)
loop_ogg(crickets, "crickets", 0.3)

# wind: slowly swelling filtered noise
n = 8 * SR
wind = lowpass(rng.standard_normal(n), 500) * (0.6 + 0.4 * np.sin(2 * np.pi * np.arange(n) / n * 2))
loop_ogg(wind, "wind", 0.5)

print(f"music loop: {LENGTH:.1f}s, {N_BARS} bars at {BPM:.0f} BPM; sound effects written")
