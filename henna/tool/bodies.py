#!/usr/bin/env python3
"""Writes lib/art/bodies.dart: the soft outlines the henna is drawn on, and where fingers, wrist and middle are."""
import pathlib
from shapely import affinity
from shapely.geometry import Point, Polygon, box
from shapely.ops import unary_union

HAND = [((238, 560), (170, 330), 33, 25), ((322, 500), (286, 205), 37, 28), ((412, 480), (416, 150), 38, 29), ((502, 505), (548, 215), 37, 28), ((560, 790), (742, 560), 46, 32)]
PALM_PTS = [(190, 585), (235, 505), (330, 470), (430, 455), (530, 480), (562, 600), (592, 700), (596, 800), (560, 905), (520, 1000), (506, 1100), (506, 1700), (264, 1700), (264, 1100), (250, 1000), (212, 890), (186, 740)]
FOOT = [((232, 452), (196, 330), 31, 28), ((290, 410), (264, 262), 33, 30), ((350, 392), (338, 222), 35, 32), ((414, 388), (416, 198), 38, 34), ((506, 410), (522, 200), 56, 48)]
FOOT_PTS = [(200, 470), (225, 400), (310, 370), (410, 360), (520, 370), (560, 450), (556, 560), (520, 700), (494, 830), (500, 950), (512, 1050), (490, 1150), (480, 1700), (262, 1700), (256, 1150), (232, 1050), (240, 950), (252, 830), (224, 700), (196, 580)]
ARM_PTS = [(236, -400), (544, -400), (566, 200), (590, 480), (628, 780), (650, 1040), (640, 1800), (140, 1800), (130, 1040), (152, 780), (190, 480), (214, 200)]


def capsule(a, b, ra, rb, n=16):
    parts = [Point(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n).buffer(ra + (rb - ra) * i / n) for i in range(n + 1)]
    return unary_union([unary_union([parts[i], parts[i + 1]]).convex_hull for i in range(n)])


def soft(pts, k=4):
    for _ in range(k):
        pts = [q for a, b in zip(pts, pts[1:] + pts[:1]) for q in ((a[0] * .75 + b[0] * .25, a[1] * .75 + b[1] * .25), (a[0] * .25 + b[0] * .75, a[1] * .25 + b[1] * .75))]
    return Polygon(pts)


def limb_body(pts, limbs, join=22):
    u = unary_union([soft(pts).buffer(12)] + [capsule(*f) for f in limbs])
    return u.buffer(join).buffer(-join).buffer(-14).buffer(14).simplify(.6)


def nums(g):
    return ', '.join(f'{v:.0f}' if abs(v - round(v)) < .05 else f'{v:.1f}' for xy in list(g.exterior.coords)[:-1] for v in xy)


def limbs(fs):
    return ', '.join(f'Limb({a[0]}, {a[1]}, {b[0]}, {b[1]}, {ra}, {rb})' for a, b, ra, rb in fs)


def mirror(fs):
    return [((780 - a[0], a[1]), (780 - b[0], b[1]), ra, rb) for a, b, ra, rb in fs]


def vines(vs, flip=False):
    return ', '.join('[' + ', '.join(str(780 - v if flip and i % 2 == 0 else v) for i, v in enumerate(line)) + ']' for line in vs)


HAND_VINES = [[330, 1190, 352, 1060, 330, 930, 385, 790, 452, 655, 502, 500, 546, 270],
              [452, 1200, 420, 1060, 470, 930, 420, 790, 340, 655, 330, 500, 290, 260],
              [260, 1160, 330, 1010, 440, 900, 400, 760, 420, 620, 410, 480, 416, 220]]
FOOT_VINES = [[300, 1180, 340, 1040, 300, 900, 360, 740, 440, 600, 498, 450, 520, 270], [470, 1180, 420, 1040, 440, 900, 380, 760, 300, 620, 280, 480, 268, 320]]
ARM_VINES = [[300, 1330, 470, 1080, 300, 830, 480, 580, 320, 330, 440, 60], [480, 1330, 310, 1100, 470, 860, 310, 620, 450, 380, 350, 60]]
MOTIF_VINES = [[200, 1180, 420, 1010, 330, 760, 470, 520, 380, 300, 560, 120], [580, 1180, 360, 1010, 450, 760, 310, 520, 400, 300, 220, 120]]

page = box(-60, -20, 840, 1310)
hand = limb_body(PALM_PTS, HAND).intersection(page)
palm = affinity.scale(hand, -1, 1, origin=(390, 0))
foot = limb_body(FOOT_PTS, FOOT, 16).intersection(page)
arm = soft(ARM_PTS).simplify(.6).intersection(page)

out = f'''// Written by tool/bodies.py. Everything is drawn in a box 780 wide and 1290 high.

/// A finger or a toe: its root, its tip and half its width at both ends.
class Limb {{
  final double x, y, tx, ty, wide, tip;
  const Limb(this.x, this.y, this.tx, this.ty, this.wide, this.tip);
}}

class Body {{
  final String id;

  /// The outline as x, y pairs; empty for a design on its own.
  final List<double> outline;
  final List<Limb> limbs;

  /// The middle of the work and how far it reaches.
  final double cx, cy, size;

  /// The wrist or ankle: its middle, lowest row, upper end and half width.
  final double cuffX, cuffY, cuffTop, cuffW;

  /// Lines a branch can climb along.
  final List<List<double>> vines;
  const Body(this.id, this.outline, this.limbs, this.cx, this.cy, this.size, this.cuffX, this.cuffY, this.cuffTop, this.cuffW, this.vines);
}}

const bodies = {{
  'hand': Body('hand', [{nums(hand)}], [{limbs(HAND)}], 392, 740, 200, 386, 1284, 1000, 140, [{vines(HAND_VINES)}]),
  'palm': Body('palm', [{nums(palm)}], [{limbs(mirror(HAND))}], 388, 740, 200, 394, 1284, 1000, 140, [{vines(HAND_VINES, True)}]),
  'foot': Body('foot', [{nums(foot)}], [{limbs(FOOT)}], 376, 640, 168, 372, 1284, 940, 142, [{vines(FOOT_VINES)}]),
  'arm': Body('arm', [{nums(arm)}], [], 390, 640, 180, 0, 0, 0, 0, [{vines(ARM_VINES)}]),
  'motif': Body('motif', [], [], 390, 645, 330, 0, 0, 0, 0, [{vines(MOTIF_VINES)}]),
}};

const bodyIds = ['hand', 'palm', 'foot', 'arm', 'motif'];
'''
pathlib.Path(__file__).resolve().parents[1].joinpath('lib/art/bodies.dart').write_text(out)
print(len(out))
