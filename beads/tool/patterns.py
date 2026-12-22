#!/usr/bin/env python3
"""Draws the ready patterns on a 29 x 29 board and writes assets/data/patterns.txt.

Each pattern is drawn from simple shapes (all original), so rerun after an edit:  python3 tool/patterns.py
Format: "# id" then "x hex" colour lines, then 29 rows; "." is an empty peg.
"""
import math
import pathlib
import sys

from PIL import Image, ImageDraw

N = 29
C = dict(k='2B2A2E', w='F7F7F2', r='D3302F', R='8E1B1F', p='F08CA6', P='FAC6D0', o='F07F2E', y='FBCB3C', Y='FFE58A', g='3E9A46', G='1F6B3A', l='9CCB5A', b='2F7BC1',
         B='1C4A86', s='8CCBEA', S='D6EEF7', v='7E57A8', V='C3A6DB', n='7A4A2A', N='B9814F', t='F0CFA0', m='8C8F95', M='C9CCD0', a='E9B08C', q='2AA6A0', i='FFFDF6')


class Board:
    def __init__(self):
        self.g = [['.'] * N for _ in range(N)]

    def put(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < N and 0 <= y < N:
            self.g[y][x] = c

    def shape(self, test, c, only=None):
        for y in range(N):
            for x in range(N):
                if test(x, y) and (only is None or self.g[y][x] in only):
                    self.g[y][x] = c

    def disc(self, cx, cy, r, c, ry=None, only=None):
        ry = ry or r
        # A whole radius would leave a single bead sticking out on each side.
        r, ry = (v + .35 if abs(v - round(v)) < .05 else v for v in (r, ry))
        self.shape(lambda x, y: ((x - cx) / r) ** 2 + ((y - cy) / ry) ** 2 <= 1.0, c, only)

    def rect(self, x0, y0, x1, y1, c, only=None):
        self.shape(lambda x, y: x0 <= x <= x1 and y0 <= y <= y1, c, only)

    def poly(self, pts, c, only=None):
        im = Image.new('1', (N * 8, N * 8))
        ImageDraw.Draw(im).polygon([(x * 8 + 4, y * 8 + 4) for x, y in pts], fill=1)
        px = im.load()
        self.shape(lambda x, y: sum(px[x * 8 + i, y * 8 + j] for i in (1, 3, 5, 7) for j in (1, 3, 5, 7)) >= 8, c, only)

    def line(self, x0, y0, x1, y1, c):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) or 1
        for i in range(n + 1):
            self.put(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, c)

    def mirror(self):
        """The left half, repeated on the right."""
        for r in self.g:
            for x in range(N // 2):
                r[N - 1 - x] = r[x]

    def edge(self, c='k', diag=False):
        """An outline around everything drawn so far."""
        old = [r[:] for r in self.g]
        near = [(1, 0), (-1, 0), (0, 1), (0, -1)] + ([(1, 1), (1, -1), (-1, 1), (-1, -1)] if diag else [])
        for y in range(N):
            for x in range(N):
                if old[y][x] == '.' and any(0 <= x + i < N and 0 <= y + j < N and old[y + j][x + i] != '.' for i, j in near):
                    self.g[y][x] = c


ALL = {}


def pattern(f):
    b = Board()
    f(b)
    ALL[f.__name__] = b
    return f


def eyes(b, x, y, gap, c='k', shine=True):
    for s in (-1, 1):
        cx = x + s * gap
        b.rect(cx - .5, y - 1, cx + .5, y + 1, c)
        if shine:
            b.put(cx - .5, y - 1, 'w')


@pattern
def heart(b):
    b.shape(lambda x, y: ((x - 14) / 11.2) ** 2 + ((14.5 - y) / 11 - .62 * math.sqrt(abs(x - 14) / 11.2)) ** 2 <= .93, 'r')
    b.edge('R')
    b.disc(8, 8, 2.2, 'p', 1.7)
    b.put(5, 11, 'p')


@pattern
def star(b):
    pts = [(14 + (13 if i % 2 == 0 else 5.7) * math.sin(i * math.pi / 5), 15 - (13 if i % 2 == 0 else 5.7) * math.cos(i * math.pi / 5)) for i in range(10)]
    b.poly(pts, 'y')
    b.edge('o')
    eyes(b, 14, 14, 3, shine=False)
    b.line(13, 18, 15, 18, 'k')
    for s in (-1, 1):
        b.put(14 + s * 5, 17, 'p')
        b.put(14 + s * 6, 17, 'p')


@pattern
def rainbow(b):
    for r, c in ((13, 'r'), (11, 'o'), (9, 'y'), (7, 'g'), (5, 'b')):
        b.shape(lambda x, y, r=r: (x - 14) ** 2 + (y - 18) ** 2 <= r * r + 2 and y <= 18, c)
    b.shape(lambda x, y: (x - 14) ** 2 + (y - 18) ** 2 <= 3 * 3 + 2 and y <= 18, '.')
    for cx in (5, 23):
        b.disc(cx - 2, 20, 2.7, 'w')
        b.disc(cx + 1, 19, 3.2, 'w')
        b.disc(cx + 3, 21, 2.2, 'w')
        b.rect(cx - 4, 21, cx + 4, 22, 'w')
    b.shape(lambda x, y: b.g[y][x] == 'w' and (y == N - 1 or b.g[y + 1][x] == '.'), 's')


@pattern
def mushroom(b):
    b.disc(14, 13, 12.4, 'r', 10.4)
    b.rect(0, 16, 28, 28, '.')
    b.rect(9, 16, 19, 25, 't')
    b.rect(10, 26, 18, 26, 't')
    b.rect(9, 16, 19, 16, 'N')
    b.disc(14, 7, 2.6, 'w')
    b.disc(6, 11, 2.2, 'w')
    b.disc(22, 11, 2.2, 'w')
    b.edge('k')
    eyes(b, 14, 20, 2.5, shine=False)
    b.put(14, 22, 'r')


@pattern
def cactus(b):
    b.rect(11, 5, 17, 21, 'g')
    b.disc(14, 5, 3.4, 'g')
    b.rect(5, 12, 10, 14, 'g')
    b.rect(5, 8, 7, 13, 'g')
    b.rect(18, 14, 23, 16, 'g')
    b.rect(21, 10, 23, 15, 'g')
    for x, y in ((12, 8), (16, 11), (12, 14), (16, 17), (6, 10), (22, 12)):
        b.put(x, y, 'l')
        b.put(x, y + 1, 'l')
    b.rect(8, 21, 20, 22, 'o')
    b.poly([(9, 23), (19, 23), (18, 27), (10, 27)], 'o')
    b.edge('k')
    b.disc(14, 1, 1.5, 'p')
    eyes(b, 14, 13, 2, shine=False)
    b.line(13, 16, 15, 16, 'k')


@pattern
def strawberry(b):
    b.poly([(3, 9), (8, 6), (20, 6), (25, 9), (24, 16), (18, 25), (14, 27), (10, 25), (4, 16)], 'r')
    for x, y in ((8, 12), (14, 11), (20, 12), (11, 16), (17, 16), (8, 19), (14, 20), (20, 19), (12, 23), (16, 23)):
        b.put(x, y, 'Y')
    b.poly([(5, 7), (9, 4), (14, 6), (19, 4), (23, 7), (18, 9), (14, 8), (10, 9)], 'g')
    b.rect(13, 2, 15, 5, 'g')
    b.edge('k')


@pattern
def watermelon(b):
    b.shape(lambda x, y: (x - 14) ** 2 + (y - 7) ** 2 <= 13.4 ** 2 and y >= 7, 'g')
    b.shape(lambda x, y: (x - 14) ** 2 + (y - 7) ** 2 <= 11.6 ** 2 and y >= 7, 'S')
    b.shape(lambda x, y: (x - 14) ** 2 + (y - 7) ** 2 <= 10.6 ** 2 and y >= 7, 'r')
    for x, y in ((8, 9), (14, 10), (20, 9), (11, 13), (17, 13), (14, 16)):
        b.put(x, y, 'k')
        b.put(x, y + 1, 'k')
    b.edge('G')


@pattern
def avocado(b):
    b.disc(14, 18, 9.4, 'G', 9)
    b.disc(14, 9, 6, 'G', 7.4)
    b.disc(14, 18, 7.8, 'l', 7.4)
    b.disc(14, 9.6, 4.4, 'l', 6)
    b.disc(14, 18.500, 6.6, 'Y', 6)
    b.disc(14, 11, 3.2, 'Y', 5)
    b.disc(14, 19, 4.3, 'n')
    b.put(12, 17, 'N')
    b.put(13, 16, 'N')
    eyes(b, 14, 11, 2, shine=False)
    b.put(14, 13, 'r')


@pattern
def icecream(b):
    b.poly([(8, 15), (20, 15), (14, 28)], 'N')
    for i in range(-3, 9):
        b.shape(lambda x, y, i=i: b.g[y][x] == 'N' and (x + y) % 4 == 0, 'n')
    b.disc(9, 11, 4.6, 'p')
    b.disc(19, 11, 4.6, 'w')
    b.disc(14, 7, 5, 'q')
    b.rect(7, 14, 21, 15, 'N')
    b.edge('k')
    b.disc(14, 1.500, 1.4, 'r')
    b.put(12, 5, 'S')
    b.put(7, 9, 'P')
    for x, y in ((14, 7), (16, 9), (12, 9)):
        b.put(x, y, 'y')


@pattern
def cupcake(b):
    b.disc(14, 13, 9.5, 'p', 4.4)
    b.disc(14, 9, 7, 'p', 4)
    b.disc(14, 5.5, 4, 'p', 3)
    b.poly([(5, 16), (23, 16), (20, 27), (8, 27)], 's')
    for x in (8, 12, 16, 20):
        b.line(x, 17, 14 + (x - 14) * .72, 26, 'b')
    for x, y, c in ((9, 12, 'y'), (13, 10, 'w'), (18, 13, 'q'), (17, 8, 'y'), (12, 6, 'q'), (22, 12, 'w'), (7, 14, 'w'), (14, 14, 'y')):
        b.put(x, y, c)
    b.edge('k')
    b.disc(14, 1.5, 1.5, 'r')


@pattern
def donut(b):
    b.disc(14, 14, 13, 'N')
    b.disc(14, 13.6, 11.6, 'p')
    for i in range(16):
        a = i * math.tau / 16
        if i % 2:
            b.put(14 + 11.8 * math.cos(a), 13.6 + 11.8 * math.sin(a), 'N')
    b.disc(14, 14, 4.6, 'N')
    b.disc(14, 14, 3.4, '.')
    for i, c in enumerate('ywbyqwbyqwyb'):
        a = i * math.tau / 12 + .3
        r = 7 if i % 2 else 9
        b.put(14 + r * math.cos(a), 14 + r * math.sin(a), c)
        b.put(14 + r * math.cos(a) + (1 if i % 3 else 0), 14 + r * math.sin(a) + (0 if i % 3 else 1), c)


@pattern
def cat(b):
    b.poly([(3, 2), (11, 8), (4, 14)], 'o')
    b.poly([(5, 5), (9, 8), (5, 11)], 'p')
    b.disc(14, 16, 11.4, 'o', 9.6)
    b.poly([(12, 7), (14, 7), (14, 11)], 'n')
    b.line(10, 8, 11, 10, 'n')
    b.rect(3, 15, 5, 15, 'n')
    b.rect(3, 18, 5, 18, 'n')
    b.disc(14, 20, 5, 'w', 3.6)
    b.mirror()
    b.edge('k')
    eyes(b, 14, 15, 5)
    b.rect(13, 18, 15, 18, 'p')
    b.put(14, 19, 'k')
    b.put(13, 20, 'k')
    b.put(15, 20, 'k')
    b.put(12, 20, 'k')
    b.put(16, 20, 'k')


@pattern
def panda(b):
    b.disc(5, 5, 3.8, 'k')
    b.disc(14, 15, 12, 'w', 11)
    b.disc(8, 15, 3.4, 'k', 3.9)
    b.mirror()
    b.edge('k')
    for s in (-1, 1):
        b.rect(14 + s * 6 - .5, 14, 14 + s * 6 + .5, 15, 'w')
        b.disc(14 + s * 9, 20, 1.6, 'P', 1.1)
    b.rect(13, 18, 15, 19, 'k')
    b.line(12, 21, 13, 22, 'k')
    b.line(16, 21, 15, 22, 'k')
    b.put(14, 21, 'k')


@pattern
def frog(b):
    b.disc(7, 7, 4.8, 'l')
    b.disc(14, 16, 12.4, 'l', 9.4)
    b.disc(7, 7, 3, 'w')
    b.rect(7, 6, 8, 8, 'k')
    b.disc(5, 19, 1.8, 'p', 1.2)
    b.mirror()
    b.edge('G')
    b.line(8, 18, 10, 20, 'G')
    b.line(10, 20, 18, 20, 'G')
    b.line(18, 20, 20, 18, 'G')
    b.put(13, 14, 'G')
    b.put(15, 14, 'G')


@pattern
def penguin(b):
    b.disc(14, 10, 8.4, 'B', 8.6)
    b.disc(14, 18, 9.6, 'B', 9)
    b.disc(10.6, 10, 3.6, 'w', 4.2)
    b.disc(14, 19, 6.6, 'w', 7)
    b.rect(11, 11, 14, 13, 'w')
    b.poly([(3, 15), (6, 14), (6, 22), (2, 22)], 'B')
    b.disc(9, 27, 3, 'o', 1.3)
    b.mirror()
    b.edge('k')
    eyes(b, 14, 10, 3.500)
    b.rect(13, 13, 15, 13, 'o')
    b.put(14, 14, 'o')
    b.rect(8, 16, 20, 17, 'r')
    b.rect(18, 18, 19, 21, 'r')


@pattern
def fox(b):
    b.poly([(1, 2), (11, 7), (3, 15)], 'o')
    b.poly([(3, 5), (8, 7), (4, 11)], 'k')
    b.poly([(2, 12), (8, 6), (14, 7), (14, 27), (12, 26), (4, 18)], 'o')
    b.poly([(2, 15), (8, 16), (14, 21), (14, 27), (12, 26), (4, 19)], 'w')
    b.mirror()
    b.edge('n')
    eyes(b, 14, 15, 5, shine=False)
    b.disc(14, 25, 1.7, 'k', 1.3)


@pattern
def whale(b):
    b.disc(12, 17, 10.6, 'b', 8.4)
    b.poly([(18, 14), (24, 13), (25, 8), (28, 6), (27, 13), (24, 20), (18, 24)], 'b')
    b.poly([(25, 13), (21, 7), (20, 4), (26, 9)], 'b')
    b.shape(lambda x, y: y >= 20 and (x - 12) ** 2 / 10.6 ** 2 + (y - 17) ** 2 / 8.4 ** 2 <= 1, 'S')
    b.edge('B')
    b.rect(5, 15, 6, 17, 'k')
    b.put(5, 15, 'w')
    b.line(3, 19, 7, 20, 'B')
    b.disc(10, 17.500, 1.2, 'p', .8)
    for x, y in ((11, 6), (11, 5), (10, 3), (9, 2), (12, 3), (13, 2), (8, 3), (14, 3), (11, 7)):
        b.put(x, y, 's')


@pattern
def ladybug(b):
    b.disc(14, 8, 6, 'k', 5)
    b.disc(14, 17, 11, 'r', 10)
    b.line(14, 7, 14, 27, 'k')
    for x, y in ((8, 14), (7, 20), (11, 24)):
        b.disc(x, y, 1.9, 'k')
    b.line(10, 3, 8, 1, 'k')
    b.rect(10, 6, 11, 8, 'w')
    b.put(11, 7, 'k')
    b.mirror()
    b.edge('R')


@pattern
def butterfly(b):
    b.disc(7, 9, 6.4, 'v', 6.8)
    b.disc(8, 20, 5.2, 'v', 5.6)
    b.disc(6.6, 9, 3.6, 'V', 4)
    b.disc(8, 20, 2.6, 'V')
    b.put(6, 8, 'y')
    b.put(7, 9, 'y')
    b.put(6, 10, 'y')
    b.put(8, 20, 'y')
    b.edge('B')
    b.rect(13, 6, 14, 24, 'k')
    b.disc(14, 6, 1.6, 'k')
    b.line(12, 4, 10, 1, 'k')
    b.mirror()


@pattern
def flower(b):
    for i in range(6):
        a = i * math.tau / 6
        b.disc(14 + 6.4 * math.sin(a), 11 - 6.4 * math.cos(a), 4.3, 'p')
    b.edge('r')
    b.disc(14, 11, 4.6, 'y')
    eyes(b, 14, 10, 2.5, shine=False)
    b.line(13, 13, 15, 13, 'k')
    b.rect(13, 22, 15, 28, 'g')
    b.poly([(15, 27), (21, 21), (25, 22), (20, 27)], 'l')
    b.poly([(13, 27), (7, 21), (3, 22), (8, 27)], 'l')


@pattern
def snowflake(b):
    for i in range(8):
        a = i * math.tau / 8
        r = 13 if i % 2 == 0 else 9.6
        dx, dy = math.sin(a), -math.cos(a)
        b.line(14, 14, 14 + r * dx, 14 + r * dy, 'b')
        for t in ((5, 3), (9, 3)) if i % 2 == 0 else ((6, 2),):
            for s in (-1, 1):
                x, y = 14 + t[0] * dx, 14 + t[0] * dy
                b.line(x, y, x + t[1] * math.sin(a + s * math.pi / 4), y - t[1] * math.cos(a + s * math.pi / 4), 's')
    b.disc(14, 14, 1.8, 'w')


@pattern
def tree(b):
    for top, bottom, half in ((4, 11, 6), (8, 17, 9), (13, 23, 12)):
        b.poly([(14, top), (14 + half, bottom), (14 - half, bottom)], 'g')
        b.rect(14 - half + 1, bottom, 14 + half - 1, bottom, 'G')
    b.rect(12, 24, 16, 27, 'n')
    b.edge('k')
    for x, y, c in ((11, 9, 'r'), (16, 11, 'y'), (9, 15, 'b'), (14, 14, 'p'), (19, 16, 'r'), (6, 21, 'y'), (12, 20, 'r'), (17, 20, 'b'), (22, 21, 'p'), (14, 18, 'y')):
        b.put(x, y, c)
    b.poly([(14, 0), (16, 3), (17, 5), (14, 4), (11, 5), (12, 3)], 'y')


@pattern
def ghost(b):
    b.disc(14, 12, 10, 'w', 10.6)
    b.rect(4, 12, 24, 24, 'w')
    for x in (4, 11, 18):
        b.disc(x + 3, 24, 3.4, 'w', 3.2)
    b.edge('v')
    b.disc(10, 12, 1.9, 'k', 2.6)
    b.disc(18, 12, 1.9, 'k', 2.6)
    b.put(9, 11, 'w')
    b.put(17, 11, 'w')
    b.disc(14, 17.6, 1.7, 'k', 1.7)
    b.put(6, 16, 'P')
    b.put(7, 16, 'P')
    b.put(21, 16, 'P')
    b.put(22, 16, 'P')


@pattern
def pumpkin(b):
    b.disc(6, 16, 5.6, 'o', 8.6)
    b.disc(10, 16, 5.6, 'o', 9.6)
    b.disc(14, 16, 5, 'o', 10)
    b.mirror()
    b.rect(13, 2, 15, 6, 'g')
    b.rect(15, 2, 17, 3, 'g')
    b.edge('n')
    for s in (-1, 1):
        b.poly([(14 + s * 5, 11), (14 + s * 8, 15), (14 + s * 3, 15)], 'k')
    b.poly([(5, 18), (23, 18), (20, 23), (8, 23)], 'k')
    b.rect(10, 18, 11, 19, 'y')
    b.rect(17, 18, 18, 19, 'y')
    b.rect(13, 22, 15, 23, 'y')


@pattern
def moon(b):
    b.disc(12, 14, 12, 'y')
    b.shape(lambda x, y: (x - 18) ** 2 + (y - 11) ** 2 <= 9.4 ** 2, '.')
    b.edge('o')
    pts = [(21 + (5.6 if i % 2 == 0 else 2.4) * math.sin(i * math.pi / 5), 10 - (5.6 if i % 2 == 0 else 2.4) * math.cos(i * math.pi / 5)) for i in range(10)]
    b.poly(pts, 'w')
    b.shape(lambda x, y: b.g[y][x] == 'w' and any(0 <= x + i < N and 0 <= y + j < N and b.g[y + j][x + i] == '.' for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))), 's')
    b.rect(6, 14, 6, 16, 'k')
    b.line(7, 19, 9, 20, 'k')


@pattern
def rocket(b):
    b.disc(14, 11, 5.6, 'w', 11)
    b.rect(9, 11, 19, 20, 'w')
    b.shape(lambda x, y: b.g[y][x] == 'w' and y <= 5, 'r')
    b.poly([(8, 14), (3, 20), (3, 23), (8, 20)], 'r')
    b.poly([(20, 14), (25, 20), (25, 23), (20, 20)], 'r')
    b.rect(11, 21, 17, 21, 'm')
    b.edge('k')
    b.disc(14, 11, 2.9, 'B')
    b.disc(14, 11, 1.9, 's')
    b.poly([(11, 23), (17, 23), (14, 28)], 'o')
    b.poly([(13, 23), (15, 23), (14, 26)], 'y')


@pattern
def football(b):
    b.disc(14, 14, 13, 'w')
    b.edge('k')
    b.poly([(14, 9), (19, 13), (17, 18), (11, 18), (9, 13)], 'k')
    for x0, y0, x1, y1 in ((14, 9, 14, 4), (19, 13, 24, 11), (17, 18, 20, 23), (11, 18, 8, 23), (9, 13, 4, 11)):
        b.line(x0, y0, x1, y1, 'm')
    inside = ('w', 'm')
    for pts in ([(10, 0), (18, 0), (16, 4), (12, 4)], [(28, 8), (28, 15), (24, 12)], [(24, 22), (18, 28), (19, 22)], [(4, 22), (10, 28), (9, 22)], [(0, 8), (0, 15), (4, 12)]):
        b.poly(pts, 'k', only=inside)


@pattern
def cherry(b):
    b.disc(7, 20, 5.8, 'r')
    b.disc(21, 21, 5.8, 'r')
    b.edge('R')
    b.line(8, 14, 14, 4, 'G')
    b.line(20, 15, 15, 4, 'G')
    b.line(9, 14, 15, 5, 'G')
    b.poly([(15, 4), (20, 1), (26, 3), (22, 7), (17, 6)], 'l')
    b.line(17, 5, 23, 3, 'G')
    b.put(5, 17, 'P')
    b.put(4, 18, 'P')
    b.put(19, 18, 'P')
    b.put(18, 19, 'P')


def main():
    here = pathlib.Path(__file__).resolve().parents[1]
    out = []
    for name, b in ALL.items():
        used = sorted({c for r in b.g for c in r if c != '.'})
        out.append(f'# {name}')
        out += [f'{c} {C[c]}' for c in used]
        out += [''.join(r) for r in b.g]
    (here / 'assets/data').mkdir(parents=True, exist_ok=True)
    (here / 'assets/data/patterns.txt').write_text('\n'.join(out) + '\n')
    if len(sys.argv) > 1:
        cell, cols = 9, 7
        rows = -(-len(ALL) // cols)
        im = Image.new('RGB', (cols * (N + 2) * cell, rows * (N + 2) * cell), '#dfe3ea')
        d = ImageDraw.Draw(im)
        for i, b in enumerate(ALL.values()):
            ox, oy = (i % cols) * (N + 2) * cell + cell, (i // cols) * (N + 2) * cell + cell
            for y, r in enumerate(b.g):
                for x, c in enumerate(r):
                    if c != '.':
                        d.ellipse([ox + x * cell, oy + y * cell, ox + x * cell + cell - 1, oy + y * cell + cell - 1], fill='#' + C[c])
        im.save(sys.argv[1])
    print(len(ALL), 'patterns')


if __name__ == '__main__':
    main()
