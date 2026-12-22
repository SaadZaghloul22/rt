#!/usr/bin/env python3
"""Synthesises the simulator's sounds into assets/sounds/. No recordings are used."""
import array
import math
import pathlib
import random
import wave

RATE = 22050
OUT = pathlib.Path(__file__).resolve().parent.parent / 'assets/sounds'


def save(name, samples, peak=.85):
    top = max(abs(s) for s in samples) or 1
    data = array.array('h', (int(s / top * peak * 32767) for s in samples))
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f'{name}.wav'), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def engine():
    """Two seconds that loop without a click: every partial completes whole cycles."""
    rnd = random.Random(4)
    n = RATE * 2
    partials = [(25, .5), (50, 1), (75, .35), (100, .7), (125, .2), (150, .4), (200, .3), (250, .15), (300, .18), (400, .08)]
    phases = [rnd.random() * math.tau for _ in partials]
    # Low rumble from a periodic noise table.
    noise = [rnd.uniform(-1, 1) for _ in range(n)]
    low, y = [0.0] * n, 0.0
    for lap in range(2):
        for i in range(n):
            y += .06 * (noise[i] - y)
            low[i] = y
    out = []
    for i in range(n):
        t = i / RATE
        s = sum(a * math.sin(math.tau * f * t + p) for (f, a), p in zip(partials, phases))
        beat = .82 + .18 * math.sin(math.tau * 12.5 * t)
        out.append(math.tanh(s * .55) * beat + low[i] * .9)
    save('engine', out)


def starter():
    rnd = random.Random(1)
    out, y = [], 0.0
    n = int(RATE * .95)
    for i in range(n):
        t = i / RATE
        wob = .55 + .45 * math.sin(math.tau * 8.5 * t)
        y += .25 * (rnd.uniform(-1, 1) - y)
        s = math.sin(math.tau * 118 * t) + .6 * math.sin(math.tau * 236 * t) + .4 * math.sin(math.tau * 61 * t)
        fade = min(1, t / .03, (n / RATE - t) / .08)
        out.append((math.tanh(s) * wob + y * .7) * fade)
    save('starter', out, .7)


def click(name, freq):
    out = []
    for i in range(int(RATE * .05)):
        t = i / RATE
        out.append(math.sin(math.tau * freq * t) * math.exp(-t * 130) + .4 * math.sin(math.tau * freq * 2.7 * t) * math.exp(-t * 220))
    save(name, out, .6)


def chime():
    out = [0.0] * int(RATE * .9)
    for start, f in ((0, 880), (.0, 1320)):
        for i in range(int(start * RATE), len(out)):
            t = i / RATE - start
            out[i] += math.sin(math.tau * f * t) * math.exp(-t * 5)
    save('chime', out, .5)


if __name__ == '__main__':
    engine()
    starter()
    click('tick', 1500)
    click('tock', 1050)
    chime()
