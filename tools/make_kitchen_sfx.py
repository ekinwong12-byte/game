#!/usr/bin/env python3
"""Synthesizes the kitchen and service sounds (no samples, free to use with the game).

    python3 tools/make_kitchen_sfx.py   # writes audio/*.wav

bubble        seamless loop of a simmering pot (pots: noodles, soups, curries)
chop          three quick knife chops on a board (sushi, salads)
pass_ding     the little bell when a plate lands on the pass
fire_alarm    short urgent double beep + whoosh for a pan fire
notepad       pencil scribble when a waiter takes an order
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from make_build_sfx import SR, bandnoise, env, sweep, t_of, write, rng


def bubble():
    n = int(2.0 * SR)
    sig = bandnoise(n, 120, 900) * 0.12
    t = 0.0
    while t < 1.95:
        f = rng.uniform(260, 620)
        d = rng.uniform(0.03, 0.07)
        i0 = int(t * SR)
        m = int(d * SR)
        pop = sweep(f, f * 1.8, d) * env(m, 0.004, d / 3)
        sig[i0:i0 + m] += pop[: n - i0] * rng.uniform(0.3, 0.7)
        t += rng.uniform(0.05, 0.16)
    # loop seamlessly: crossfade the end into the start
    k = int(0.1 * SR)
    sig[:k] = sig[:k] * np.linspace(0, 1, k) + sig[-k:] * np.linspace(1, 0, k)
    return sig[: n - k]


def chop():
    n = int(0.6 * SR)
    sig = np.zeros(n)
    for i in range(3):
        i0 = int((0.02 + i * 0.17) * SR)
        m = int(0.09 * SR)
        hit = bandnoise(m, 1500, 6000) * env(m, 0.0005, 0.012) * 1.4 + np.sin(2 * np.pi * 240 * t_of(m / SR)) * env(m, 0.001, 0.02) * 0.6
        sig[i0:i0 + m] += hit
    return sig


def pass_ding():
    n = int(0.9 * SR)
    t = t_of(0.9)
    return (np.sin(2 * np.pi * 1760 * t) + 0.4 * np.sin(2 * np.pi * 3520 * t) + 0.2 * np.sin(2 * np.pi * 5280 * t)) * env(n, 0.001, 0.25)


def fire_alarm():
    n = int(0.75 * SR)
    sig = np.zeros(n)
    for k in range(2):
        i0 = int(k * 0.2 * SR)
        m = int(0.14 * SR)
        sig[i0:i0 + m] += np.sign(np.sin(2 * np.pi * 1320 * t_of(m / SR))) * env(m, 0.002, 0.2) * 0.45
    whoosh = bandnoise(n, 300, 2500) * np.sin(np.linspace(0, np.pi, n)) ** 2 * 0.8
    return sig + whoosh


def notepad():
    n = int(0.5 * SR)
    scratch = bandnoise(n, 2500, 8000) * (0.5 + 0.5 * np.sin(2 * np.pi * 14 * t_of(0.5))) ** 2
    return scratch * np.sin(np.linspace(0, np.pi, n)) ** 0.5


if __name__ == "__main__":
    write("bubble", bubble(), 0.6)
    write("chop", chop(), 0.7)
    write("pass_ding", pass_ding(), 0.5)
    write("fire_alarm", fire_alarm(), 0.6)
    write("notepad", notepad(), 0.45)
