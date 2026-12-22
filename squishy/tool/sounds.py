#!/usr/bin/env python3
"""Synthesises the squishy sounds into assets/sounds/. No recordings are used."""
import array
import math
import pathlib
import random
import wave

RATE = 22050
OUT = pathlib.Path(__file__).resolve().parent.parent / 'assets/sounds'


def save(name, samples, peak=.8):
    top = max(abs(s) for s in samples) or 1
    data = array.array('h', (int(s / top * peak * 32767) for s in samples))
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f'{name}.wav'), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def squish(name, seed, length, start, end, bubbles):
    """Wet, soft: filtered noise whose colour slides, with little bubble pops on top."""
    rnd = random.Random(seed)
    n = int(RATE * length)
    out = [0.0] * n
    y = z = 0.0
    for i in range(n):
        t = i / n
        cut = start + (end - start) * t
        k = 1 - math.exp(-math.tau * cut / RATE)
        x = rnd.uniform(-1, 1)
        y += k * (x - y)
        z += k * (y - z)
        env = math.sin(math.pi * min(1, t * 1.05)) ** 1.6 * (1 + .5 * math.sin(math.tau * (9 + 6 * t) * t))
        out[i] = z * env * 3
    for _ in range(bubbles):
        at = int(rnd.uniform(.12, .8) * n)
        f = rnd.uniform(260, 620)
        size = rnd.uniform(.25, .6)
        for i in range(at, min(n, at + int(RATE * .06))):
            u = (i - at) / RATE
            out[i] += size * math.sin(math.tau * (f + 3800 * u) * u) * math.exp(-u * 75)
    save(name, out)


def pop():
    out = []
    for i in range(int(RATE * .11)):
        t = i / RATE
        out.append(math.sin(math.tau * (220 + 2600 * t) * t) * math.exp(-t * 38))
    save('pop', out, .7)


def win():
    out = [0.0] * int(RATE * 1.1)
    for k, f in enumerate((523.25, 659.25, 783.99, 1046.5)):
        for i in range(int(k * .11 * RATE), len(out)):
            t = i / RATE - k * .11
            out[i] += (math.sin(math.tau * f * t) + .3 * math.sin(math.tau * 2 * f * t)) * math.exp(-t * 5.5)
    save('win', out, .6)


if __name__ == '__main__':
    squish('squish1', 1, .42, 500, 1500, 3)
    squish('squish2', 2, .5, 700, 1100, 5)
    squish('squish3', 3, .36, 400, 1900, 2)
    squish('release', 4, .3, 1500, 420, 1)
    pop()
    win()
