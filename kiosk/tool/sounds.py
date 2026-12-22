#!/usr/bin/env python3
"""Synthesises the kiosk's sounds into assets/sounds/. No recordings are used."""
import array
import math
import pathlib
import random
import wave

RATE = 22050
OUT = pathlib.Path(__file__).resolve().parent.parent / 'assets/sounds'


def save(name, samples, peak=.7):
    top = max(abs(s) for s in samples) or 1
    n = len(samples)
    fade = int(RATE * .01)
    data = array.array('h', (int(s / top * peak * 32767 * min(1, (n - i) / fade)) for i, s in enumerate(samples)))
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f'{name}.wav'), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def tones(length, parts):
    """parts: (start, frequency, loudness, decay); every tone rings and fades."""
    out = [0.0] * int(RATE * length)
    for start, f, loud, decay in parts:
        a = int(start * RATE)
        for i in range(a, len(out)):
            t = (i - a) / RATE
            out[i] += loud * math.sin(math.tau * f * t) * math.exp(-t * decay) * min(1, t * 400)
    return out


def bell():  # the little brass bell on the door
    save('bell', tones(.7, [(0, 2093, 1, 7), (0, 5274, .4, 11), (.13, 1760, .9, 7), (.13, 4435, .35, 11)]), .5)


def item():  # something put down on wood
    rnd = random.Random(3)
    out = tones(.12, [(0, 190, 1, 45), (0, 410, .5, 60)])
    for i in range(int(RATE * .012)):
        out[i] += rnd.uniform(-1, 1) * .5
    save('item', out, .75)


def coin():
    save('coin', tones(.35, [(0, 3520, 1, 16), (0, 5587, .7, 18), (.05, 4186, .8, 14), (.05, 7040, .4, 20)]), .4)


def till():  # drawer, then "ching"
    out = tones(.75, [(.09, 2637, 1, 7), (.09, 3951, .7, 8), (.12, 5274, .5, 9), (0, 140, .9, 40)])
    save('till', out, .55)


def wrong():
    out = []
    for i in range(int(RATE * .38)):
        t = i / RATE
        f = 196 if t < .17 else 155.6
        out.append((math.sin(math.tau * f * t) + .5 * math.sin(math.tau * 2 * f * t) + .3 * math.sin(math.tau * 3 * f * t)) * (1 if t < .15 or .19 < t else .1) * (1 - t * 1.6))
    save('wrong', out, .5)


def happy():
    save('happy', tones(.5, [(0, 659.25, .8, 9), (.08, 880, 1, 7), (0, 1318.5, .2, 12), (.08, 1760, .25, 11)]), .5)


def close():  # the shutter comes down, a short closing tune
    rnd = random.Random(8)
    out = tones(1.9, [(.75, 523.25, 1, 5), (.93, 659.25, 1, 5), (1.11, 783.99, 1, 4), (1.29, 1046.5, 1.1, 3.5)])
    for k in range(14):
        a = int((.04 + k * .045) * RATE)
        for i in range(int(RATE * .03)):
            out[a + i] += rnd.uniform(-1, 1) * .8 * math.exp(-i / RATE * 110)
    save('close', out, .55)


if __name__ == '__main__':
    for f in (bell, item, coin, till, wrong, happy, close):
        f()
