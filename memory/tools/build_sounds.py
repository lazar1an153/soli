#!/usr/bin/env python3
"""Makes every sound in assets/sounds. Only needed to change them."""
import wave
from pathlib import Path
import numpy as np

OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"
RATE = 44100
rng = np.random.default_rng(5)


def bar(hz, seconds=.9, bright=.3):
    """A wooden bar struck with a soft mallet."""
    t = np.arange(int(RATE * seconds)) / RATE
    return (np.sin(2 * np.pi * hz * t) * np.exp(-t * 5.5) + bright * np.sin(2 * np.pi * hz * 3.93 * t) * np.exp(-t * 19)
            + .08 * np.sin(2 * np.pi * hz * 9.2 * t) * np.exp(-t * 45)) * np.minimum(t * 700, 1)


def mix(parts):
    """parts: (start, sound, volume)"""
    out = np.zeros(max(int(s * RATE) + len(a) for s, a, _ in parts))
    for s, a, v in parts:
        i = int(s * RATE)
        out[i:i + len(a)] += a * v
    return out


def swish(seconds, low, high, volume_curve):
    n = int(RATE * seconds)
    spec = np.fft.rfft(rng.normal(size=n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    spec *= np.exp(-((np.log(f + 1) - np.log((low * high) ** .5)) / np.log(high / low)) ** 2 * 3)
    a = np.fft.irfft(spec, n)
    return a / np.abs(a).max() * volume_curve(np.linspace(0, 1, n))


def slide(f0, f1, seconds):
    t = np.arange(int(RATE * seconds)) / RATE
    k = t / seconds
    return np.sin(2 * np.pi * np.cumsum(f0 * (f1 / f0) ** k) / RATE) * np.sin(np.pi * k) ** .7


def save(name, a, peak=.6):
    a = a * peak / np.abs(a).max()
    n = min(400, len(a))
    a[-n:] *= np.linspace(1, 0, n)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((a * 32767).astype("<i2").tobytes())


note = lambda n: 440 * 2 ** ((n - 69) / 12)
save("flip", swish(.13, 900, 5200, lambda k: np.sin(np.pi * k ** .6) ** 2), .32)
save("slide", swish(.34, 300, 1800, lambda k: np.sin(np.pi * k) ** 1.5), .25)
save("match", mix([(0, bar(note(72)), .8), (.09, bar(note(76)), .8), (.18, bar(note(79)), 1)]))
save("miss", mix([(0, bar(note(55), .5, .15), .9), (.13, bar(note(51), .6, .15), 1)]), .42)
save("click", bar(note(79), .16, .5), .25)
save("pop", mix([(0, slide(260, 720, .13), 1)]), .35)
save("win", mix([(i * .11, bar(note(n), 1.2), .7) for i, n in enumerate((60, 64, 67, 72, 76, 79, 84))] + [(.88, bar(note(n), 1.6), .6) for n in (72, 76, 79, 84)]))
save("burst", swish(.7, 120, 1600, lambda k: np.exp(-k * 6) * np.minimum(k * 60, 1)), .3)
# One note for each animal in Follow the Animals: a scale where any two sound well together.
for i, n in enumerate((60, 62, 64, 67, 69, 72, 74, 76, 79, 81, 84, 86)):
    save(f"note_{i}", bar(note(n), 1.0), .55)
