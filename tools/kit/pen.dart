// ignore_for_file: unnecessary_this
// Ornaments drawn from a seed (copied into apps as lib/art/pen.dart by tools/new_app.py).
//
// Pen keeps a transform and collects marks (lines, solid shapes, or gaps that let the ground
// show through) into stages. The code sticks to plain numbers and simple statements so
// tools/preview.mjs can run it outside Flutter.
import 'dart:math';
import 'dart:ui';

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

