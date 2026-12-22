// ignore_for_file: unnecessary_this
// The henna artist: every design is drawn from a seed, so nothing here is a copied picture.
//
// Pen keeps a transform and collects marks (lines, solid shapes, or gaps in the colour of the
// skin) into stages, which are also the steps of the drawing lesson. The code sticks to plain
// numbers and simple statements so tool/preview.mjs can run it outside Flutter.
import 'dart:math';
import 'dart:ui';

import 'bodies.dart';

/// A small generator of our own: a saved design must look the same after every update.
class Rand {
  int s;
  Rand(this.s);

  double next() {
    this.s = (this.s * 48271) % 2147483647;
    return this.s / 2147483647;
  }

  int pick(int n) => (this.next() * n).floor();

  double between(double a, double b) => a + (b - a) * this.next();
}

/// Seeds that follow each other must not give look-alikes, so the bits are stirred first.
Rand randFor(int seed) {
  final r = Rand((seed * 7919 + 101) % 2147483646 + 1);
  for (var i = 0; i < 6; i++) {
    r.s = max(1, r.s ^ (r.s >> 11));
    r.next();
  }
  return r;
}

class Mark {
  final Path path;

  /// Line width; 0 for a solid shape.
  final double width;

  /// Drawn in the colour of the skin instead of the henna.
  final bool gap;
  Mark(this.path, this.width, this.gap);
}

class Stage {
  /// What is being drawn, a key into the app's words.
  final String key;
  final List<Mark> marks = [];
  Stage(this.key);
}

class Pen {
  final Rand r;
  final List<Stage> stages = [];

  /// Where the name goes: x, y, width, height, or empty.
  final List<double> nameBox = [];
  final List<List<double>> stack = [];
  double a = 1;
  double b = 0;
  double c = 0;
  double d = 1;
  double e = 0;
  double f = 0;
  Path p = Path();
  Pen(this.r);

  void stage(String key) {
    this.stages.add(Stage(key));
  }

  void push() {
    this.stack.add([this.a, this.b, this.c, this.d, this.e, this.f]);
  }

  void pop() {
    final m = this.stack.removeLast();
    this.a = m[0];
    this.b = m[1];
    this.c = m[2];
    this.d = m[3];
    this.e = m[4];
    this.f = m[5];
  }

  void move(double x, double y) {
    this.e += this.a * x + this.c * y;
    this.f += this.b * x + this.d * y;
  }

  void turn(double deg) {
    final k = cos(deg * pi / 180);
    final s = sin(deg * pi / 180);
    final a = this.a * k + this.c * s;
    final b = this.b * k + this.d * s;
    this.c = this.c * k - this.a * s;
    this.d = this.d * k - this.b * s;
    this.a = a;
    this.b = b;
  }

  void zoom(double sx, double sy) {
    this.a *= sx;
    this.b *= sx;
    this.c *= sy;
    this.d *= sy;
  }

  void at(double x, double y, double deg, double s, void Function() draw) {
    this.push();
    this.move(x, y);
    this.turn(deg);
    this.zoom(s, s);
    draw();
    this.pop();
  }

  void ring(int n, double radius, double deg, void Function() draw) {
    for (var i = 0; i < n; i++) {
      this.push();
      this.turn(360 / n * i + deg);
      this.move(0, -radius);
      draw();
      this.pop();
    }
  }

  // The path under the pen, in local coordinates.
  double px(double x, double y) => this.a * x + this.c * y + this.e;

  double py(double x, double y) => this.b * x + this.d * y + this.f;

  void m(double x, double y) {
    this.p.moveTo(this.px(x, y), this.py(x, y));
  }

  void l(double x, double y) {
    this.p.lineTo(this.px(x, y), this.py(x, y));
  }

  void q(double x1, double y1, double x, double y) {
    this.p.quadraticBezierTo(this.px(x1, y1), this.py(x1, y1), this.px(x, y), this.py(x, y));
  }

  void k(double x1, double y1, double x2, double y2, double x, double y) {
    this.p.cubicTo(this.px(x1, y1), this.py(x1, y1), this.px(x2, y2), this.py(x2, y2), this.px(x, y), this.py(x, y));
  }

  void z() {
    this.p.close();
  }

  void put(double width, bool gap) {
    final scale = sqrt((this.a * this.d - this.b * this.c).abs());
    this.stages.last.marks.add(Mark(this.p, width * scale, gap));
    this.p = Path();
  }

  void line(double w) {
    this.put(w, false);
  }

  void fill() {
    this.put(0, false);
  }

  void cut() {
    this.put(0, true);
  }

  void cutLine(double w) {
    this.put(w, true);
  }

  // Shapes.
  void circlePath(double r) {
    final h = r * .5523;
    this.m(0, -r);
    this.k(h, -r, r, -h, r, 0);
    this.k(r, h, h, r, 0, r);
    this.k(-h, r, -r, h, -r, 0);
    this.k(-r, -h, -h, -r, 0, -r);
    this.z();
  }

  void circle(double r, double w) {
    this.circlePath(r);
    this.line(w);
  }

  void dot(double x, double y, double r) {
    this.push();
    this.move(x, y);
    this.circlePath(r);
    this.fill();
    this.pop();
  }

  /// Dots getting smaller, going up.
  void trail(int n, double r, double gap) {
    for (var i = 0; i < n; i++) {
      this.dot(0, -gap * i * (1 - i * .06), max(1.4, r * (1 - i * .2)));
    }
  }

  void petalPath(double l, double w) {
    this.m(0, 0);
    this.k(w, -l * .28, w * .95, -l * .72, 0, -l);
    this.k(-w * .95, -l * .72, -w, -l * .28, 0, 0);
    this.z();
  }

  void petal(double l, double w, String kind) {
    this.petalPath(l, w);
    if (kind == 'full') {
      this.fill();
      return;
    }
    this.line(2.8);
    if (kind == 'double') {
      this.push();
      this.move(0, -l * .1);
      this.petalPath(l * .62, w * .52);
      this.fill();
      this.pop();
    } else if (kind == 'rib') {
      this.m(0, -l * .08);
      this.l(0, -l * .84);
      for (var i = 0; i < 4; i++) {
        final t = .2 + i * .155;
        this.m(-w * .5, -l * (t + .13));
        this.l(0, -l * t);
        this.l(w * .5, -l * (t + .13));
      }
      this.line(1.7);
    } else if (kind == 'shade') {
      for (var i = 1; i < 4; i++) {
        final x = w * .18 * i;
        this.m(-x, -l * (.3 + .03 * i));
        this.q(-x * .8, -l * .58, 0, -l * .87);
        this.q(x * .8, -l * .58, x, -l * (.3 + .03 * i));
      }
      this.line(1.6);
    } else if (kind == 'dots') {
      this.dot(0, -l * .3, w * .2);
      this.dot(0, -l * .48, w * .24);
      this.dot(0, -l * .66, w * .16);
    }
  }

  void leaf(double l, double w) {
    this.petalPath(l, w);
    this.fill();
    this.m(0, -l * .1);
    this.l(0, -l * .8);
    this.cutLine(1.9);
  }

  void openLeaf(double l, double w) {
    this.petalPath(l, w);
    this.line(2.6);
    this.m(0, 0);
    this.l(0, -l * .86);
    for (var i = 0; i < 4; i++) {
      final t = .16 + i * .17;
      this.m(-w * .52, -l * (t + .15));
      this.l(0, -l * t);
      this.l(w * .52, -l * (t + .15));
    }
    this.line(1.6);
  }

  void curl(double l, double s) {
    this.m(0, 0);
    this.k(s * l * .1, -l * .5, s * l * .5, -l * .75, s * l * .62, -l * .42);
    this.k(s * l * .68, -l * .18, s * l * .36, -l * .16, s * l * .4, -l * .36);
    this.line(2.8);
    this.dot(s * l * .42, -l * .36, 3.2);
  }

  /// A round flower that covers what is under it.
  void flower(double r, int n, String kind) {
    this.ring(n, r * .22, 0, () {
      this.m(-r * .16, 0);
      this.k(-r * 3.3 / n, -r * .34, -r * 2.1 / n, -r * .86, 0, -r * .7);
      this.k(r * 2.1 / n, -r * .86, r * 3.3 / n, -r * .34, r * .16, 0);
      this.z();
      this.cut();
      this.m(-r * .16, 0);
      this.k(-r * 3.3 / n, -r * .34, -r * 2.1 / n, -r * .86, 0, -r * .7);
      this.k(r * 2.1 / n, -r * .86, r * 3.3 / n, -r * .34, r * .16, 0);
      this.line(3.2);
      if (kind == 'bold') {
        this.m(-r * .1, -r * .06);
        this.k(-r * 1.9 / n, -r * .32, -r * 1.2 / n, -r * .62, 0, -r * .52);
        this.k(r * 1.2 / n, -r * .62, r * 1.9 / n, -r * .32, r * .1, -r * .06);
        this.z();
        this.fill();
      } else {
        for (var i = -1; i < 2; i++) {
          this.m(i * r * .08, -r * .08);
          this.l(i * r * .8 / n, -r * (i == 0 ? .5 : .42));
        }
        this.line(1.7);
      }
    });
    this.circlePath(r * .25);
    this.cut();
    this.circle(r * .25, 3);
    this.dot(0, 0, r * .12);
    this.ring(8, r * .185, 0, () {
      this.dot(0, 0, max(1.2, r * .022));
    });
  }

  void paisleyPath(double l) {
    this.m(l * .3, -l);
    this.k(-l * .5, -l * .98, -l * .74, -l * .2, -l * .42, l * .1);
    this.k(-l * .2, l * .32, l * .26, l * .32, l * .42, l * .04);
    this.k(l * .56, -l * .24, l * .2, -l * .42, l * .04, -l * .6);
    this.k(-l * .04, -l * .74, l * .1, -l * .92, l * .3, -l);
    this.z();
  }

  /// The mango shape; [s] is the side its tip leans to.
  void paisley(double l, double s, String kind) {
    this.push();
    this.zoom(s, 1);
    this.paisleyPath(l);
    this.cut();
    this.paisleyPath(l);
    this.line(3.4);
    this.push();
    this.move(0, -l * .02);
    this.zoom(.8, .8);
    this.paisleyPath(l);
    this.line(1.9);
    this.pop();
    if (kind == 'flower') {
      this.at(0, -l * .04, 0, 1, () {
        this.ring(8, l * .06, 0, () {
          this.petal(l * .15, l * .055, 'full');
        });
        this.dot(0, 0, l * .04);
      });
      this.at(-l * .16, -l * .42, 8, 1, () {
        this.petal(l * .26, l * .07, 'full');
      });
    } else if (kind == 'net') {
      this.push();
      this.move(-l * .02, -l * .04);
      this.zoom(.58, .58);
      this.paisleyPath(l);
      this.fill();
      this.pop();
      this.at(-l * .02, 0, 0, 1, () {
        this.ring(6, l * .1, 0, () {
          this.circlePath(l * .032);
          this.cut();
        });
        this.circlePath(l * .045);
        this.cut();
      });
    } else {
      for (var i = 0; i < 4; i++) {
        this.m(-l * (.34 - i * .02), -l * (.06 + i * .15));
        this.q(-l * .1, l * (.06 - i * .16), l * (.24 - i * .09), -l * (.1 + i * .14));
      }
      this.line(1.9);
      this.dot(0, l * .1, l * .035);
    }
    // Little drops around the back of the shape.
    final back = [-.5, -.72, -100, -.62, -.4, -88, -.6, -.08, -66, -.36, .22, -30, 0, .32, 0, .34, .2, 34];
    for (var i = 0; i < 6; i++) {
      this.at(back[i * 3] * l, back[i * 3 + 1] * l, back[i * 3 + 2] + 180 * (i > 2 ? 1 : 0), 1, () {
        this.petal(l * .13, l * .045, 'full');
      });
    }
    this.pop();
  }

  /// Half circles standing on a circle.
  void scallop(int n, double r, double h, double w, bool dots) {
    final t = 2 * pi / n;
    for (var i = 0; i < n; i++) {
      final o = t * i;
      final u = o + t;
      final v = (o + u) / 2;
      this.m(r * sin(o), -r * cos(o));
      this.q((r + 2 * h) * sin(v), -(r + 2 * h) * cos(v), r * sin(u), -r * cos(u));
    }
    this.line(w);
    if (dots) {
      this.ring(n, r + h + 7, 180 / n, () {
        this.dot(0, 0, 2.6);
      });
    }
  }

  void lotus(double l, String kind) {
    for (final s in [-1.0, 1.0]) {
      this.at(0, 0, s * 58, 1, () {
        this.petal(l * .74, l * .16, 'open');
      });
      this.at(0, 0, s * 30, 1, () {
        this.petal(l * .88, l * .2, 'shade');
      });
    }
    this.petalPath(l, l * .24);
    this.cut();
    this.petal(l, l * .24, kind);
  }

  double bandHeight(String kind) {
    final h = {'lines': 13.0, 'thick': 16.0, 'dots': 18.0, 'petals': 33.0, 'net': 36.0, 'zig': 27.0, 'waves': 25.0, 'leaves': 34.0, 'diamonds': 38.0, 'checks': 34.0, 'gap': 9.0};
    return h[kind] ?? 20.0;
  }

  /// One row across something [w] wide on each side of the middle. It grows upwards from y = 0.
  void band(double w, String kind) {
    if (kind == 'lines') {
      this.m(-w, -2);
      this.l(w, -2);
      this.m(-w, -9);
      this.l(w, -9);
      this.line(2.4);
    } else if (kind == 'thick') {
      this.m(-w, -6);
      this.l(w, -6);
      this.line(8);
      this.m(-w, -14);
      this.l(w, -14);
      this.line(2);
    } else if (kind == 'dots') {
      final n = max(2, (w / 11).round());
      for (var i = 0; i <= n; i++) {
        this.dot(-w * .86 + 1.72 * w * i / n, -9, i % 2 == 0 ? 3.6 : 2.4);
      }
    } else if (kind == 'petals') {
      final n = max(3, (w / 10).round());
      for (var i = 0; i < n; i++) {
        this.at(-w + (i + .5) * 2 * w / n, -3, 0, 1, () {
          this.petal(27, w / n * .95, 'double');
        });
      }
      this.m(-w, -2);
      this.l(w, -2);
      this.line(2.4);
    } else if (kind == 'net') {
      final n = max(2, (w / 14).round());
      final s = 2 * w / n;
      for (var i = 0; i < n; i++) {
        this.m(-w + i * s, -4);
        this.l(-w + (i + 1) * s, -32);
        this.m(-w + i * s, -32);
        this.l(-w + (i + 1) * s, -4);
      }
      this.line(1.7);
      for (var i = 0; i <= n; i++) {
        this.dot(-w + i * s, -18, 2.7);
      }
      this.m(-w, -3);
      this.l(w, -3);
      this.m(-w, -33);
      this.l(w, -33);
      this.line(2.6);
    } else if (kind == 'zig') {
      final n = max(3, (w / 9).round());
      final s = 2 * w / n;
      this.m(-w, -3);
      for (var i = 0; i < n; i++) {
        this.l(-w + (i + .5) * s, -21);
        this.l(-w + (i + 1) * s, -3);
      }
      this.z();
      this.fill();
      this.m(-w, -3);
      this.l(w, -3);
      this.m(-w, -24);
      this.l(w, -24);
      this.line(2.2);
    } else if (kind == 'waves') {
      final n = max(3, (w / 10).round());
      final s = 2 * w / n;
      for (var i = 0; i < n; i++) {
        this.m(-w + i * s, -3);
        this.q(-w + (i + .5) * s, -31, -w + (i + 1) * s, -3);
        this.m(-w + (i + .24) * s, -3);
        this.q(-w + (i + .5) * s, -17, -w + (i + .76) * s, -3);
      }
      this.m(-w, -2);
      this.l(w, -2);
      this.line(2);
      for (var i = 0; i <= n; i++) {
        this.dot(-w + i * s, -17, 2.4);
      }
    } else if (kind == 'leaves') {
      final n = max(2, (w / 14).round());
      for (final s in [-1.0, 1.0]) {
        for (var i = 0; i < n; i++) {
          this.at(s * (i + .1) * w / n, -4, s * 38, 1, () {
            this.petal(32, 6.5, i % 2 == 0 ? 'full' : 'open');
          });
        }
      }
      this.m(-w, -2);
      this.l(w, -2);
      this.line(2.4);
    } else if (kind == 'diamonds') {
      final n = max(1, (w / 17).round());
      final s = 2 * w / n;
      for (var i = 0; i < n; i++) {
        final x = -w + (i + .5) * s;
        this.diamond(x, -19, s * .5, 15, 2.4);
        this.diamond(x, -19, s * .24, 7, 0);
      }
      for (var i = 0; i <= n; i++) {
        final x = -w + i * s;
        this.m(x - s * .28, -3);
        this.l(x, -12);
        this.l(x + s * .28, -3);
        this.z();
        this.m(x - s * .28, -35);
        this.l(x, -26);
        this.l(x + s * .28, -35);
        this.z();
      }
      this.fill();
      this.m(-w, -3);
      this.l(w, -3);
      this.m(-w, -35);
      this.l(w, -35);
      this.line(2.4);
    } else if (kind == 'checks') {
      final n = max(4, (w / 7).round());
      final s = 2 * w / n;
      for (var i = 0; i < n; i++) {
        final y = i % 2 == 0 ? -17.0 : -31.0;
        this.m(-w + i * s, y);
        this.l(-w + (i + 1) * s, y);
        this.l(-w + (i + 1) * s, y + 14);
        this.l(-w + i * s, y + 14);
        this.z();
      }
      this.fill();
      this.m(-w, -3);
      this.l(w, -3);
      this.m(-w, -31);
      this.l(w, -31);
      this.line(2.2);
    }
  }

  void diamond(double x, double y, double w, double h, double pen) {
    this.m(x, y - h);
    this.l(x + w, y);
    this.l(x, y + h);
    this.l(x - w, y);
    this.z();
    this.put(pen, false);
  }

  /// Rows from [y] upwards until [top], the way a wrist or an ankle is dressed.
  void cuff(double x, double y, double top, double w, List<String> kinds) {
    var i = 0;
    var at = y;
    while (at - this.bandHeight(kinds[i % kinds.length]) > top) {
      final kind = kinds[i % kinds.length];
      this.at(x, at, 0, 1, () {
        this.band(w, kind);
      });
      at -= this.bandHeight(kind);
      i++;
    }
  }
}

/// Shuffles in place with our own generator.
List<String> mixed(List<String> l, Rand r) {
  for (var i = l.length - 1; i > 0; i--) {
    final j = r.pick(i + 1);
    final t = l[i];
    l[i] = l[j];
    l[j] = t;
  }
  return l;
}

/// Rings of petals around a middle; with a name, the middle stays empty for it.
void mandala(Pen p, double size, bool named, bool light) {
  final r = p.r;
  final n = [8, 10, 12][r.pick(3)];
  final kinds = mixed(['double', 'shade', 'rib', 'dots'], r);
  final u = size / 200;
  var at = 0.0;
  p.stage('middle');
  if (named) {
    p.nameBox.addAll([p.e, p.f, 124 * u, 84 * u]);
    p.circle(76 * u, 2.8);
    p.circle(82 * u, 1.8);
    p.ring(24, 89 * u, 0, () {
      p.dot(0, 0, 2.6 * u);
    });
    p.circle(96 * u, 1.8);
    at = 96 * u;
  } else {
    p.dot(0, 0, size * .05);
    p.ring(n, size * .075, 0, () {
      p.petal(size * .17, size * .42 / n, 'full');
    });
    p.circle(size * .26, 2.8);
    p.circle(size * .285, 1.7);
    at = size * .285;
  }
  p.stage('petals');
  final long = named ? size * .26 : size * .28;
  final m = named ? n + 4 : n;
  p.ring(m, at + 2, 0, () {
    p.petal(long, at * 2.5 / m + size * .03, kinds[0]);
  });
  p.ring(m, at + 2, 180 / m, () {
    p.petal(long * .6, size * .032, 'full');
  });
  at += long;
  p.stage('rings');
  p.circle(at + 2, 2);
  p.ring(n * 3, at + 8, 0, () {
    p.dot(0, 0, 2.7 * u);
  });
  p.circle(at + 14, 2);
  final edge = r.pick(3);
  if (edge == 0) {
    p.scallop(n * 2, at + 14, size * .055, 2.4, false);
    p.ring(n * 2, at + 14, 180 / n / 2, () {
      p.petal(size * .05, size * .016, 'full');
    });
  } else if (edge == 1) {
    p.ring(n * 4, at + 14, 0, () {
      p.m(-size * .03, 0);
      p.l(0, -size * .06);
      p.l(size * .03, 0);
      p.z();
      p.fill();
    });
    p.circle(at + 16 + size * .06, 2);
  } else {
    p.scallop(n * 2, at + 14, size * .04, 5, false);
    p.scallop(n * 2, at + 20, size * .055, 1.8, false);
  }
  if (light) {
    p.ring(n * 2, at + 24 + size * .07, 0, () {
      p.dot(0, 0, 3 * u);
    });
    return;
  }
  p.stage('crown');
  final out = at + 14 + size * .05;
  final tall = max(size * .22, size * 1.05 - out);
  if (r.pick(2) == 0) {
    p.ring(n, out, 180 / n, () {
      p.petal(tall, size * .98 / n, kinds[1]);
    });
    p.ring(n, out + 4, 0, () {
      p.petal(tall * .42, size * .05, 'full');
      p.move(0, -tall * .56);
      p.trail(3, 3.6 * u, 11 * u);
    });
  } else {
    p.ring(n, out, 180 / n, () {
      p.lotus(tall * .96, kinds[1]);
    });
    p.ring(n, out + tall * .62, 0, () {
      p.trail(4, 3.8 * u, 11 * u);
    });
  }
}

/// Points along a soft line through [pts] (x, y pairs): x, y and heading for each.
List<List<double>> along(List<double> pts, int n) {
  final out = [[0.0]];
  out.clear();
  final segs = pts.length ~/ 2 - 1;
  for (var i = 0; i <= n; i++) {
    final t = min(segs - .0001, segs * i / n);
    final j = t.floor();
    final v = t - j;
    final at = [max(0, j - 1), j, j + 1, min(segs, j + 2)];
    var x = 0.0;
    var y = 0.0;
    var dx = 0.0;
    var dy = 0.0;
    // Catmull-Rom weights and their slopes.
    final w = [-.5 * v * v * v + v * v - .5 * v, 1.5 * v * v * v - 2.5 * v * v + 1, -1.5 * v * v * v + 2 * v * v + .5 * v, .5 * v * v * v - .5 * v * v];
    final s = [-1.5 * v * v + 2 * v - .5, 4.5 * v * v - 5 * v, -4.5 * v * v + 4 * v + .5, 1.5 * v * v - v];
    for (var m = 0; m < 4; m++) {
      x += w[m] * pts[at[m] * 2];
      y += w[m] * pts[at[m] * 2 + 1];
      dx += s[m] * pts[at[m] * 2];
      dy += s[m] * pts[at[m] * 2 + 1];
    }
    out.add([x, y, atan2(dx, -dy) * 180 / pi]);
  }
  return out;
}

/// A climbing branch with leaves, curls and flowers, the heart of the Gulf style.
void vine(Pen p, List<double> pts, double size, bool bold) {
  final r = p.r;
  final n = (pts.length ~/ 2 - 1) * 2;
  final line = along(pts, 60);
  final spots = along(pts, n);
  p.stage('branch');
  p.m(line[0][0], line[0][1]);
  for (var i = 1; i < line.length; i++) {
    p.l(line[i][0], line[i][1]);
  }
  p.line(bold ? 5 : 3.4);
  p.stage('leaves');
  for (var i = 0; i <= n; i++) {
    final o = spots[i];
    final k = size * (i > n * .7 ? 1 - (i / n - .7) * 1.9 : 1);
    final out = i % 2 == 0 ? 38.0 : 0.0;
    for (final s in [-1.0, 1.0]) {
      p.at(o[0], o[1], o[2] + s * r.between(40, 56), k, () {
        p.move(0, -out);
        p.leaf(76, 17);
      });
      p.at(o[0], o[1], o[2] + s * r.between(82, 104), k, () {
        p.move(0, -out);
        if (bold || i % 2 == 0) {
          p.leaf(54, 13);
        } else {
          p.openLeaf(72, 17);
        }
      });
    }
  }
  p.stage('curls');
  for (var i = 0; i < n; i++) {
    final o = spots[i];
    if (i > n * .75) {
      break;
    }
    final s = i % 2 == 0 ? -1.0 : 1.0;
    p.at(o[0], o[1], o[2] + s * 66, size, () {
      p.curl(i % 2 == 0 ? 150 : 118, s);
    });
    p.at(o[0], o[1], o[2] - s * 70, size, () {
      p.move(0, i % 2 == 0 ? -112 : -90);
      p.trail(3, 4.4, 12);
    });
  }
  p.stage('flowers');
  final petals = 5 + r.pick(3);
  for (var i = 0; i <= n; i += 2) {
    final o = spots[i];
    final big = [.7, 1.0, .82, 1.12][(i ~/ 2 + r.pick(2)) % 4];
    final fade = i > n * .7 ? 1 - (i / n - .7) * 1.9 : 1.0;
    p.at(o[0], o[1], r.between(0, 60), 1, () {
      p.flower(60 * size * big * fade, petals, bold ? 'bold' : 'fine');
    });
  }
}

/// A row of finger or toe work, by style.
void finger(Pen p, Limb limb, String style, List<String> kinds) {
  final len = sqrt(pow(limb.tx - limb.x, 2) + pow(limb.ty - limb.y, 2));
  final deg = atan2(limb.tx - limb.x, limb.y - limb.ty) * 180 / pi;
  double wide(double t) => limb.wide + (limb.tip - limb.wide) * t + 3;
  void cap(double t, double dip) {
    final w = wide(t);
    p.m(-w, -len * t);
    p.q(0, -len * t + dip, w, -len * t);
    p.l(w, -len - limb.tip - 8);
    p.l(-w, -len - limb.tip - 8);
    p.z();
    p.fill();
  }

  p.at(limb.x, limb.y, deg, 1, () {
    if (style == 'indian') {
      cap(.86, len * .07);
      p.m(-wide(1), -len * .835);
      p.q(0, -len * .765, wide(1), -len * .835);
      p.line(2.4);
      var t = .73;
      for (var i = 0; i < kinds.length; i++) {
        final h = p.bandHeight(kinds[i]) / len;
        if (t - h < .2) {
          break;
        }
        p.at(0, -len * (t - h), 0, 1, () {
          p.band(wide(t), kinds[i]);
        });
        t -= h;
      }
      p.at(0, -len * (t - .17), 0, 1, () {
        p.petal(len * .15, 14, 'shade');
        p.move(0, 14);
        p.dot(0, 0, 3.4);
      });
    } else if (style == 'sudani') {
      cap(.6, -len * .1);
      p.at(0, -len * .5, 0, 1, () {
        p.band(wide(.5), 'thick');
      });
      p.at(0, -len * .38, 0, 1, () {
        p.band(wide(.4), kinds[0] == 'net' || kinds[0] == 'petals' ? 'zig' : 'diamonds');
      });
      p.at(0, -len * .32, 0, 1, () {
        p.band(wide(.32), 'thick');
      });
      p.at(0, -len * .08, 0, 1, () {
        p.leaf(len * .19, 14);
      });
    } else if (style == 'maghribi') {
      cap(.82, 0);
      p.at(0, -len * .75, 0, 1, () {
        p.band(wide(.8), 'lines');
      });
      p.at(0, -len * .54, 0, 1, () {
        p.band(wide(.6), kinds[0] == 'zig' ? 'diamonds' : 'zig');
      });
      p.diamond(0, -len * .4, limb.wide * .62, len * .1, 2.8);
      p.diamond(0, -len * .4, limb.wide * .3, len * .05, 0);
      p.at(0, -len * .24, 0, 1, () {
        p.band(wide(.3), 'lines');
      });
      p.dot(0, -len * .17, 4);
      p.dot(0, -len * .11, 3);
    } else if (style == 'khaleeji') {
      cap(.88, len * .06);
      p.at(0, -len * .66, 0, 1, () {
        p.ring(6, 4, 0, () {
          p.petal(17, 6, 'full');
        });
      });
      p.at(0, -len * .5, 0, 1, () {
        p.move(0, 0);
        p.dot(0, 0, 4);
        p.dot(0, len * .06, 3);
        p.dot(0, len * .11, 2.2);
      });
    } else {
      p.at(0, -len * .62, 0, 1, () {
        p.band(wide(.6), 'lines');
      });
      p.at(0, -len * .7, 0, 1, () {
        p.petal(len * .13, 8, 'full');
        for (final s in [-1.0, 1.0]) {
          p.at(0, 0, s * 42, 1, () {
            p.petal(len * .1, 6, 'full');
          });
        }
      });
      p.dot(0, -len * .5, 3.4);
    }
  });
}

void indian(Pen p, Body o, bool named) {
  final r = p.r;
  p.stage('fingers');
  for (final limb in o.limbs) {
    finger(p, limb, 'indian', mixed(['petals', 'net', 'zig', 'leaves', 'waves', 'lines', 'diamonds', 'lines'], r));
  }
  final plan = named || o.id == 'motif' ? 0 : r.pick(3);
  if (plan == 1 && o.id != 'arm') {
    // Mango shapes climbing across, with a flower between them.
    final s = o.id == 'palm' ? -1.0 : 1.0;
    p.stage('paisley');
    final kinds = mixed(['flower', 'net', 'lines'], r);
    p.at(o.cx - s * o.size * .3, o.cy + o.size * .72, s * 10, 1, () {
      p.paisley(o.size * .8, s, kinds[0]);
    });
    p.at(o.cx + s * o.size * .46, o.cy + o.size * .2, s * -20, 1, () {
      p.paisley(o.size * .7, -s, kinds[1]);
    });
    p.at(o.cx - s * o.size * .42, o.cy - o.size * .4, s * 18, 1, () {
      p.paisley(o.size * .6, s, kinds[2]);
    });
    p.stage('flowers');
    p.at(o.cx - s * o.size * .52, o.cy + o.size * .02, 0, 1, () {
      p.flower(o.size * .24, 8, 'fine');
    });
    p.at(o.cx + s * o.size * .56, o.cy + o.size * .72, 0, 1, () {
      p.flower(o.size * .28, 7, 'fine');
    });
    p.at(o.cx + s * o.size * .24, o.cy - o.size * .72, 0, 1, () {
      p.flower(o.size * .3, 7, 'fine');
    });
    p.stage('leaves');
    final spots = [.02, .02, 26, -.78, .3, -96, .78, -.42, 52, .84, .44, 100, .1, .98, 170, -.16, -.86, -14, .56, -.86, 34, -.82, -.62, -54, .06, -.3, 60, -.74, 1.02, -140, .06, .5, 200, .3, 1.02, 150];
    for (var i = 0; i < 12; i++) {
      p.at(o.cx + s * o.size * spots[i * 3], o.cy + o.size * spots[i * 3 + 1], s * spots[i * 3 + 2], o.size / 200, () {
        p.leaf(42, 11);
        p.move(0, -52);
        p.trail(3, 3.6, 10);
      });
    }
  } else if (plan == 2 && o.id != 'arm') {
    // A half wheel rising from the wrist and a net above it.
    p.at(o.cx, o.cy + o.size * .4, 0, 1, () {
      mandala(p, o.size * .9, false, false);
    });
    p.stage('net');
    p.at(o.cx, o.cy - o.size * .78, 0, 1, () {
      final k = o.size * .15;
      for (var i = -3; i < 4; i++) {
        for (var j = 0; j < 3; j++) {
          if ((i + j) % 2 == 0) {
            p.at(i * k, -j * k, 0, 1, () {
              p.diamond(0, 0, k, k, 2);
              p.ring(4, 2, 0, () {
                p.petal(k * .42, k * .12, 'full');
              });
            });
          }
        }
      }
    });
  } else if (o.id == 'arm') {
    for (final y in [250.0, 800.0]) {
      p.at(o.cx, y, 0, 1, () {
        mandala(p, y < 500 ? 150 : 172, named && y > 500, false);
      });
    }
  } else {
    p.at(o.cx, o.cy, 0, 1, () {
      mandala(p, o.size, named, false);
    });
  }
  if (o.cuffY > 0) {
    p.stage('cuff');
    p.cuff(o.cuffX, o.cuffY, o.cuffTop + (plan == 2 ? 50 : 0), o.cuffW, mixed(['petals', 'net', 'waves', 'zig', 'leaves', 'diamonds', 'lines'], r));
  }
  if (o.id == 'arm') {
    p.stage('cuff');
    p.cuff(o.cx, 590, 452, 260, mixed(['petals', 'net', 'waves', 'leaves', 'diamonds'], r));
    p.cuff(o.cx, 1290, 1010, 260, mixed(['petals', 'net', 'waves', 'leaves', 'diamonds', 'zig'], r));
    p.cuff(o.cx, 74, -20, 260, ['petals', 'net']);
  }
}

void khaleeji(Pen p, Body o, bool named) {
  final r = p.r;
  final vines = o.vines[r.pick(o.vines.length)];
  vine(p, vines, o.id == 'motif' ? 1.5 : (o.id == 'arm' ? 1.25 : 1), false);
  p.stage('fingers');
  for (final limb in o.limbs) {
    // The finger the branch ends on needs nothing more.
    if ((limb.tx - vines[vines.length - 2]).abs() > 60) {
      finger(p, limb, 'khaleeji', []);
    }
  }
  if (named) {
    final k = o.id == 'motif' ? 1.5 : 1.0;
    p.stage('frame');
    p.at(o.cx, o.cy + (o.id == 'motif' ? 0 : 40), 0, k, () {
      nameFrame(p, 118, 58);
    });
  }
  if (o.cuffY > 0) {
    p.stage('cuff');
    p.at(o.cuffX, o.cuffTop + 210, 0, 1, () {
      p.band(o.cuffW, 'lines');
      p.move(0, -14);
      p.band(o.cuffW, 'dots');
    });
  }
}

/// A leaf-shaped frame, twice [w] wide, that hides what is under it and holds the name.
void nameFrame(Pen p, double w, double h) {
  void shape(double k) {
    p.m(-w * k, 0);
    p.k(-w * .62 * k, -h * 1.1 * k, w * .62 * k, -h * 1.1 * k, w * k, 0);
    p.k(w * .62 * k, h * 1.1 * k, -w * .62 * k, h * 1.1 * k, -w * k, 0);
    p.z();
  }

  shape(1.12);
  p.cut();
  shape(1.1);
  p.line(3.4);
  shape(1);
  p.line(1.9);
  for (final s in [-1.0, 1.0]) {
    p.at(s * w * 1.12, 0, s * 90, 1, () {
      p.petal(30, 9, 'full');
      p.move(0, -40);
      p.trail(3, 3.6, 10);
    });
    p.at(0, s * h * .92, s > 0 ? 180 : 0, 1, () {
      p.lotus(30, 'full');
    });
  }
  final k = sqrt((p.a * p.d - p.b * p.c).abs());
  p.nameBox.addAll([p.e, p.f, w * 1.42 * k, h * 1.12 * k]);
}

void sudani(Pen p, Body o, bool named) {
  final r = p.r;
  p.stage('fingers');
  final kinds = mixed(['petals', 'zig', 'net', 'checks'], r);
  for (final limb in o.limbs) {
    finger(p, limb, 'sudani', kinds);
  }
  final n = 6 + 2 * r.pick(2);
  void bloom(double size, bool withName) {
    p.stage('petals');
    final inner = withName ? size * .44 : size * .2;
    p.ring(n, inner, 0, () {
      p.petalPath(size - inner, size * 1.9 / n);
      p.fill();
      p.push();
      p.move(0, -(size - inner) * .16);
      p.petalPath((size - inner) * .62, size * .8 / n);
      p.cut();
      p.move(0, -(size - inner) * .1);
      p.petalPath((size - inner) * .4, size * .36 / n);
      p.fill();
      p.pop();
    });
    p.ring(n, inner + size * .16, 180 / n, () {
      p.petal(size * .5, size * .07, 'full');
      p.move(0, -size * .62);
      p.trail(3, 5.4, 15);
    });
    p.stage('middle');
    p.circlePath(inner * 1.02);
    p.cut();
    p.circle(inner, 7);
    if (withName) {
      p.circle(inner - 10, 2.4);
      p.nameBox.addAll([p.e, p.f, inner * 1.6, inner * 1.08]);
    } else {
      p.dot(0, 0, inner * .5);
      p.ring(10, inner * .72, 0, () {
        p.dot(0, 0, 3.2);
      });
    }
  }

  void spray(double x, double y, double deg, double s) {
    p.at(x, y, deg, s, () {
      p.m(0, 0);
      p.q(10, -60, 0, -128);
      p.line(5);
      for (var i = 0; i < 3; i++) {
        for (final k in [-1.0, 1.0]) {
          p.at(3, -22 - i * 34, k * 52, 1, () {
            p.leaf(56 - i * 8, 17 - i * 2);
          });
        }
      }
      p.at(0, -122, 0, 1, () {
        p.leaf(50, 16);
      });
    });
  }

  if (o.id == 'arm') {
    for (final y in [300.0, 860.0]) {
      p.at(o.cx, y, 0, 1, () {
        bloom(y < 500 ? 150 : 176, named && y > 500);
      });
    }
    p.stage('leaves');
    for (final s in [-1.0, 1.0]) {
      spray(o.cx + s * 60, 640, s * 38, .9);
      spray(o.cx + s * 40, 510, s * 150, .7);
    }
    p.stage('cuff');
    p.cuff(o.cx, 1290, 1140, 260, ['thick', 'checks', 'thick', 'zig']);
    p.cuff(o.cx, 96, -20, 260, ['thick', 'diamonds', 'thick']);
    return;
  }
  p.stage('leaves');
  final s = o.id == 'palm' ? -1.0 : 1.0;
  final u = o.size / 200;
  if (o.id == 'motif') {
    for (var i = 0; i < 4; i++) {
      final a = (45 + 90 * i) * pi / 180;
      spray(o.cx + o.size * .8 * sin(a), o.cy - o.size * .8 * cos(a), 45 + 90.0 * i, 1.1);
    }
  } else {
    spray(o.cx - s * 60 * u, o.cy - 120 * u, s * -16, .92 * u);
    spray(o.cx + s * 96 * u, o.cy - 108 * u, s * 26, .92 * u);
    spray(o.cx - s * 70 * u, o.cy + 132 * u, s * -164, .86 * u);
    spray(o.cx + s * 70 * u, o.cy + 140 * u, s * 166, .86 * u);
  }
  p.at(o.cx, o.cy, 0, 1, () {
    bloom(o.size * (named ? .98 : .86), named);
  });
  if (o.cuffY > 0) {
    p.stage('cuff');
    p.cuff(o.cuffX, o.cuffY, o.cuffTop + 60, o.cuffW, [
      ['thick', 'checks', 'thick', 'zig'],
      ['thick', 'diamonds', 'thick', 'dots'],
      ['thick', 'zig', 'gap', 'zig']
    ][r.pick(3)]);
  }
}

void maghribi(Pen p, Body o, bool named) {
  final r = p.r;
  final kinds = mixed(['zig', 'net', 'lines'], r);
  p.stage('fingers');
  for (final limb in o.limbs) {
    finger(p, limb, 'maghribi', kinds);
  }
  void tile(double w, double h, bool withName) {
    // Diamonds inside diamonds, edged with teeth.
    p.stage('diamond');
    p.diamond(0, 0, w, h, 4);
    p.diamond(0, 0, w * .92, h * .92, 2);
    final n = 7;
    for (final sx in [-1.0, 1.0]) {
      for (final sy in [-1.0, 1.0]) {
        for (var i = 0; i < n; i++) {
          final t = i / n;
          final v = (i + 1) / n;
          final m = (t + v) / 2;
          p.m(sx * w * .92 * t, sy * h * .92 * (1 - t));
          p.l(sx * w * .78 * m, sy * h * .78 * (1 - m));
          p.l(sx * w * .92 * v, sy * h * .92 * (1 - v));
          p.z();
        }
      }
    }
    p.fill();
    p.stage('middle');
    p.diamond(0, 0, w * .74, h * .74, 2.6);
    if (withName) {
      p.nameBox.addAll([p.e, p.f, w * .86, h * .52]);
      p.at(0, -h * .5, 0, 1, () {
        p.diamond(0, 0, w * .09, h * .08, 0);
      });
      p.at(0, h * .5, 0, 1, () {
        p.diamond(0, 0, w * .09, h * .08, 0);
      });
      return;
    }
    final k = 4;
    for (var i = 0; i < k; i++) {
      for (var j = 0; j < k; j++) {
        final x = (i - j) * w * .74 / k;
        final y = (i + j - k + 1) * h * .74 / k;
        p.diamond(x, y, w * .7 / k, h * .7 / k, 2);
        if ((i + j) % 2 == 0) {
          p.diamond(x, y, w * .42 / k, h * .42 / k, 0);
        } else {
          p.dot(x, y, w * .022);
          for (final s in [-1.0, 1.0]) {
            p.dot(x + s * w * .06, y, w * .013);
            p.dot(x, y + s * h * .06, w * .013);
          }
        }
      }
    }
  }

  void star(double size, bool withName) {
    p.stage('diamond');
    for (final k in [1.0, .93]) {
      for (final turn in [0.0, 45.0]) {
        p.at(0, 0, turn, 1, () {
          p.m(-size * .7 * k, -size * .7 * k);
          p.l(size * .7 * k, -size * .7 * k);
          p.l(size * .7 * k, size * .7 * k);
          p.l(-size * .7 * k, size * .7 * k);
          p.z();
        });
      }
      p.line(k == 1 ? 4 : 2);
    }
    p.ring(8, size * .8, 0, () {
      p.diamond(0, 0, size * .06, size * .1, 0);
    });
    p.ring(8, size * .64, 22.5, () {
      p.m(-size * .13, 0);
      p.l(0, -size * .13);
      p.l(size * .13, 0);
      p.z();
    });
    p.fill();
    p.stage('middle');
    p.circle(size * .6, 2.6);
    if (withName) {
      p.circle(size * .54, 2);
      p.ring(16, size * .57, 0, () {
        p.dot(0, 0, 2);
      });
      p.nameBox.addAll([p.e, p.f, size * .92, size * .58]);
    } else {
      p.ring(16, size * .59, 0, () {
        p.m(-size * .1, 0);
        p.l(0, size * .16);
        p.l(size * .1, 0);
        p.z();
        p.line(2);
        p.diamond(0, size * .045, size * .028, size * .038, 0);
      });
      p.circle(size * .4, 2.6);
      p.ring(8, size * .06, 0, () {
        p.diamond(0, -size * .15, size * .058, size * .15, 2.4);
        p.diamond(0, -size * .15, size * .028, size * .08, 0);
      });
      p.dot(0, 0, size * .045);
    }
    p.stage('corners');
    p.ring(8, size * 1.1, 22.5, () {
      p.diamond(0, 0, size * .09, size * .11, 2.6);
      p.diamond(0, 0, size * .04, size * .05, 0);
    });
    p.ring(8, size * 1.08, 0, () {
      p.trail(3, 4.2, 12);
    });
  }

  final round = r.pick(2) == 1;
  void corners(double w, double h) {
    p.stage('corners');
    for (final sx in [-1.0, 1.0]) {
      for (final sy in [-1.0, 1.0]) {
        p.at(sx * w * .66, sy * h * .62, 0, 1, () {
          p.diamond(0, 0, w * .2, h * .18, 2.6);
          p.diamond(0, 0, w * .1, h * .09, 0);
        });
        p.at(sx * w * .34, sy * h * .92, 0, 1, () {
          p.diamond(0, 0, w * .09, h * .08, 0);
        });
        p.at(sx * w * .96, sy * h * .3, 0, 1, () {
          p.diamond(0, 0, w * .09, h * .08, 0);
        });
      }
    }
  }

  if (o.id == 'arm') {
    for (final y in [290.0, 830.0]) {
      p.at(o.cx, y, 0, 1, () {
        if (round) {
          star(y < 500 ? 132 : 158, named && y > 500);
        } else {
          tile(y < 500 ? 118 : 142, y < 500 ? 170 : 200, named && y > 500);
          corners(y < 500 ? 118 : 142, y < 500 ? 170 : 200);
        }
      });
    }
    p.stage('cuff');
    p.cuff(o.cx, 610, 480, 260, ['lines', 'diamonds', 'zig', 'lines']);
    p.cuff(o.cx, 1290, 1060, 260, ['lines', 'net', 'zig', 'diamonds', 'lines', 'checks']);
    p.cuff(o.cx, 100, -20, 260, ['lines', 'zig', 'net']);
    return;
  }
  final w = o.id == 'motif' ? 250.0 : o.size * .82;
  final h = o.id == 'motif' ? 330.0 : o.size * 1.06;
  p.at(o.cx, o.cy, 0, 1, () {
    if (round) {
      star(o.size * .9, named);
    } else {
      tile(w, h, named);
      corners(w, h);
    }
  });
  if (o.cuffY > 0) {
    p.stage('cuff');
    p.cuff(o.cuffX, o.cuffY, o.cuffTop, o.cuffW, [
      ['lines', 'diamonds', 'zig', 'lines', 'net'],
      ['lines', 'net', 'checks', 'lines', 'zig'],
      ['lines', 'zig', 'diamonds', 'zig', 'lines']
    ][r.pick(3)]);
  }
}

void simple(Pen p, Body o, bool named) {
  final r = p.r;
  final plan = r.pick(3);
  p.stage('fingers');
  for (final limb in o.limbs) {
    finger(p, limb, 'simple', []);
  }
  final top = o.limbs.length > 2 ? o.limbs[2].y - 10 : o.cy - o.size * 1.3;
  final topX = o.limbs.length > 2 ? o.limbs[2].x : o.cx;
  if (plan == 2 && !named) {
    p.stage('moon');
    p.at(o.cx, o.cy, -28, o.size / 200, () {
      p.m(40, -112);
      p.k(-100, -130, -150, 40, -40, 104);
      p.k(20, 136, 84, 110, 104, 62);
      p.k(40, 90, -44, 60, -44, -14);
      p.k(-44, -66, -10, -100, 40, -112);
      p.z();
      p.line(3);
      p.at(-62, 24, -64, 1, () {
        p.openLeaf(66, 17);
      });
      p.at(-20, 76, -116, 1, () {
        p.openLeaf(58, 15);
      });
      p.at(-58, -46, -14, 1, () {
        p.openLeaf(52, 13);
      });
    });
    p.stage('flowers');
    p.at(o.cx + o.size * .24, o.cy - o.size * .08, 0, 1, () {
      p.flower(o.size * .3, 6, 'fine');
    });
    p.at(o.cx + o.size * .1, o.cy - o.size * .62, 0, 1, () {
      p.trail(4, 6, 20);
    });
  } else if (plan == 1 && !named) {
    p.stage('flowers');
    final chain = along([o.cx - o.size * .7, o.cy + o.size * .9, o.cx - o.size * .2, o.cy + o.size * .4, o.cx + o.size * .1, o.cy - o.size * .2, topX, top], 5);
    for (var i = 0; i < 6; i++) {
      final v = chain[i];
      p.at(v[0], v[1], v[2], 1, () {
        for (final s in [-1.0, 1.0]) {
          p.at(0, 0, s * 66, 1, () {
            p.move(0, -o.size * [.17, .12, .14, .11, .08, .06][i]);
            p.leaf(o.size * .24, o.size * .055);
          });
        }
        p.flower(o.size * [.3, .22, .26, .2, .16, .12][i], 6, 'fine');
      });
    }
  } else {
    p.at(o.cx, o.cy, 0, 1, () {
      mandala(p, o.size * (o.id == 'motif' ? .8 : .72), named, true);
    });
    if (o.id != 'motif') {
      p.stage('chain');
      final from = o.cy - o.size * .74;
      final n = max(2, ((from - top) / 15).round());
      for (var i = 0; i < n; i++) {
        p.dot(o.cx + (topX - o.cx) * i / n, from + (top - from) * i / n, i % 2 == 0 ? 4.4 : 3);
      }
    }
  }
  if (o.id == 'arm') {
    p.stage('cuff');
    for (final y in [170.0, 1130.0]) {
      p.at(o.cx, y, 0, 1, () {
        p.band(260, 'lines');
        p.move(0, -14);
        p.band(260, 'leaves');
      });
    }
  }
  if (o.cuffY > 0) {
    p.stage('cuff');
    p.at(o.cuffX, o.cuffTop + 90, 0, 1, () {
      p.band(o.cuffW, 'lines');
      p.move(0, -14);
      p.band(o.cuffW, ['dots', 'waves', 'leaves'][r.pick(3)]);
    });
  }
}

const styles = ['khaleeji', 'indian', 'sudani', 'maghribi', 'simple'];

/// Draws one design. The same style, body and seed always give the same picture.
Pen compose(String style, String body, int seed, bool named) {
  final p = Pen(randFor(seed));
  final o = bodies[body]!;
  if (style == 'indian') {
    indian(p, o, named);
  } else if (style == 'sudani') {
    sudani(p, o, named);
  } else if (style == 'maghribi') {
    maghribi(p, o, named);
  } else if (style == 'simple') {
    simple(p, o, named);
  } else {
    khaleeji(p, o, named);
  }
  p.stages.removeWhere((s) => s.marks.isEmpty);
  return p;
}

const lessons = ['dots', 'leaf', 'curl', 'petals', 'flower', 'paisley', 'lotus', 'net', 'band', 'mandala'];

/// The small shapes, drawn large and slowly.
Pen lesson(String id) {
  final p = Pen(randFor(3));
  p.move(390, 645);
  if (id == 'dots') {
    p.stage('chain');
    for (var i = 0; i < 9; i++) {
      p.dot(-240 + i * 60.0, 0, i % 2 == 0 ? 22 : 13);
    }
    p.stage('details');
    for (final s in [-1.0, 1.0]) {
      for (var i = 0; i < 5; i++) {
        p.at(-240 + i * 120.0, s * 60, s > 0 ? 180 : 0, 1, () {
          p.trail(4, 13, 44);
        });
      }
    }
  } else if (id == 'leaf') {
    p.stage('outline');
    p.move(0, 260);
    p.petalPath(520, 130);
    p.line(9);
    p.stage('fill');
    p.petalPath(520, 130);
    p.fill();
    p.stage('details');
    p.m(0, -50);
    p.l(0, -420);
    for (var i = 0; i < 4; i++) {
      p.m(-54, -170 - i * 70.0);
      p.l(0, -110 - i * 70.0);
      p.l(54, -170 - i * 70.0);
    }
    p.cutLine(8);
  } else if (id == 'curl') {
    p.stage('curls');
    p.at(-150, 230, 0, 3.6, () {
      p.curl(120, 1);
    });
    p.stage('leaves');
    p.at(-150, 230, -30, 1, () {
      p.leaf(220, 48);
    });
    p.at(-150, 230, 78, 1, () {
      p.leaf(180, 42);
    });
  } else if (id == 'petals') {
    p.zoom(2.4, 2.4);
    p.stage('middle');
    p.dot(0, 0, 14);
    p.circle(26, 2.8);
    p.stage('petals');
    p.ring(4, 29, 0, () {
      p.petal(94, 25, 'double');
    });
    p.ring(4, 29, 45, () {
      p.petal(94, 25, 'double');
    });
    p.stage('details');
    p.ring(8, 82, 22.5, () {
      p.petal(38, 7.5, 'full');
      p.move(0, -51);
      p.trail(3, 4.2, 12);
    });
  } else if (id == 'flower') {
    p.zoom(2.7, 2.7);
    p.stage('flowers');
    p.flower(104, 6, 'fine');
    p.stage('leaves');
    for (final s in [-1.0, 1.0]) {
      p.at(s * 40, 62, s * 128, 1, () {
        p.move(0, -16);
        p.leaf(78, 19);
      });
    }
  } else if (id == 'paisley') {
    p.move(0, 110);
    p.zoom(2.5, 2.5);
    p.stage('outline');
    p.paisleyPath(160);
    p.line(3.4);
    p.stage('paisley');
    p.paisley(160, 1, 'flower');
  } else if (id == 'lotus') {
    p.move(0, 190);
    p.zoom(2.6, 2.6);
    p.stage('petals');
    p.lotus(165, 'shade');
    p.stage('details');
    p.at(0, 34, 0, 1, () {
      p.band(74, 'waves');
    });
  } else if (id == 'net') {
    const reach = 225.0;
    for (final way in [1.0, -1.0]) {
      p.stage(way > 0 ? 'net' : 'details');
      for (var i = -4; i < 5; i++) {
        final c = i * 90.0;
        final from = max(-reach, -reach - c);
        final to = min(reach, reach - c);
        p.m(way * from, from + c);
        p.l(way * to, to + c);
      }
      p.line(6);
    }
    p.stage('fill');
    for (var i = -4; i < 4; i++) {
      for (var j = -4; j < 4; j++) {
        final x = 45.0 * (j - i);
        final y = 45.0 * (i + j + 1);
        if (x.abs() < 200 && y.abs() < 200) {
          p.dot(x, y, 11);
        }
      }
    }
  } else if (id == 'band') {
    p.stage('cuff');
    p.at(0, 210, 0, 3.4, () {
      p.cuff(0, 0, -128, 84, ['petals', 'zig', 'net', 'waves']);
    });
  } else {
    p.zoom(1.55, 1.55);
    mandala(p, 194, false, false);
  }
  p.stages.removeWhere((s) => s.marks.isEmpty);
  return p;
}
