#!/usr/bin/env python3
"""Makes every sound in assets/sounds. Only needed to change them."""
import wave
from pathlib import Path
import numpy as np

OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"
RATE = 44100
rng = np.random.default_rng(8)


def mix(parts):
    """parts: (start, sound, volume)"""
    out = np.zeros(max(int(s * RATE) + len(a) for s, a, _ in parts))
    for s, a, v in parts:
        i = int(s * RATE)
        out[i:i + len(a)] += a * v
    return out


def noise(seconds, low, high):
    n = int(RATE * seconds)
    spec = np.fft.rfft(rng.normal(size=n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    spec *= np.exp(-((np.log(f + 1) - np.log((low * high) ** .5)) / np.log(high / low)) ** 2 * 3)
    a = np.fft.irfft(spec, n)
    return a / np.abs(a).max()


def ring(partials, seconds):
    """partials: (hz, volume, how fast it dies away)"""
    t = np.arange(int(RATE * seconds)) / RATE
    return sum(v * np.sin(2 * np.pi * hz * t + i) * np.exp(-t * d) for i, (hz, v, d) in enumerate(partials)) * np.minimum(t * 4000, 1)


def fade(a, rate):
    return a * np.exp(-np.arange(len(a)) / RATE * rate)


def on_felt(k):
    """A die landing on padded wood: a dull knock with a little click on top."""
    return mix([(0, ring([(175 * k, 1, 42), (390 * k, .5, 65), (1500 * k, .22, 160)], .16), 1), (0, fade(noise(.05, 900, 5000), 130), .3)])


def on_die(k):
    """Two dice touching: short, hard and bright."""
    return mix([(0, ring([(2350 * k, 1, 150), (3900 * k, .7, 190), (6100 * k, .35, 260), (900 * k, .4, 130)], .09), 1), (0, fade(noise(.02, 3000, 12000), 400), .4)])


def bell(hz, seconds=.9):
    return ring([(hz, 1, 5.5), (hz * 2, .25, 8), (hz * 3.93, .3, 19), (hz * 9.2, .08, 45)], seconds)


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
for i, k in enumerate((.88, 1, 1.13)):
    save(f"hit_{i}", on_felt(k), .7)
    save(f"clack_{i}", on_die(k), .4)
# Five dice in a leather cup: many muffled knocks, in time with six shakes.
knocks = []
for shake in range(6):
    for _ in range(9):
        at = shake * .095 + abs(rng.normal(0, .022))
        k = rng.uniform(.75, 1.25)
        knocks.append((at, mix([(0, on_felt(k * 1.5), .7), (0, on_die(k * .62), .35)]), rng.uniform(.3, 1)))
save("rattle", mix(knocks), .6)
save("tap", mix([(0, on_felt(1.6), .8), (0, on_die(.7), .25)]), .35)
save("click", ring([(1250, 1, 90), (2600, .3, 140)], .06), .2)
stroke = lambda s: noise(s, 1800, 7000) * np.sin(np.pi * np.linspace(0, 1, int(RATE * s))) ** .6
save("write", mix([(0, stroke(.09), .8), (.11, stroke(.07), .7), (.2, stroke(.12), 1)]), .22)
save("cross", stroke(.22), .24)
save("good", mix([(0, bell(note(72)), .8), (.09, bell(note(76)), .8), (.18, bell(note(79)), 1)]), .45)
save("kniffel", mix([(i * .075, bell(note(n), 1.1), .7) for i, n in enumerate((60, 64, 67, 72, 76, 79, 84, 88))] + [(.68, bell(note(n), 1.7), .6) for n in (72, 76, 79, 84, 91)]))
save("win", mix([(i * .11, bell(note(n), 1.2), .7) for i, n in enumerate((60, 64, 67, 72, 76, 79, 84))] + [(.88, bell(note(n), 1.6), .6) for n in (72, 76, 79, 84)]))
save("lose", mix([(0, bell(note(67), 1), .8), (.2, bell(note(64), 1), .8), (.4, bell(note(60), 1.3), 1)]), .4)
save("burst", noise(.7, 120, 1600) * np.exp(-np.linspace(0, 6, int(RATE * .7))), .3)
