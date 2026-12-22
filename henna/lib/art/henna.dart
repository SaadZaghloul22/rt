// ignore_for_file: unnecessary_this
// The henna artist: every design is drawn from a seed, so nothing here is a copied picture.
// The stages of a design are also the steps of the drawing lesson.
import 'dart:math';

import 'bodies.dart';
import 'pen.dart';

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
  final n = 6 + 2 * r.pick(3);
  final fat = r.between(1.55, 2.1);
  final heart = r.pick(3);
  final plan = r.pick(3);
  void bloom(double size, bool withName) {
    p.stage('petals');
    final inner = withName ? size * .44 : size * .2;
    p.ring(n, inner, 0, () {
      p.petalPath(size - inner, size * fat / n);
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
      if (heart == 0) {
        p.dot(0, 0, inner * .5);
        p.ring(10, inner * .72, 0, () {
          p.dot(0, 0, 3.2);
        });
      } else if (heart == 1) {
        p.ring(6, 2, 0, () {
          p.petal(inner * .82, inner * .24, 'full');
        });
      } else {
        p.circle(inner * .55, 5);
        p.dot(0, 0, inner * .24);
      }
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
  } else if (plan == 1) {
    // Branches climb on one side only, small blooms answer on the other.
    spray(o.cx - s * 92 * u, o.cy - 84 * u, s * -10, 1.05 * u);
    spray(o.cx + s * 4 * u, o.cy - 138 * u, s * 8, .8 * u);
    spray(o.cx + s * 60 * u, o.cy + 140 * u, s * 166, .9 * u);
    for (final at in [[104.0, -150.0, 34.0], [-70.0, 176.0, 30.0]]) {
      p.at(o.cx + s * at[0] * u, o.cy + at[1] * u, 0, u, () {
        p.flower(at[2] * 1.5, 6, 'bold');
      });
    }
  } else if (plan == 2) {
    // A row of solid drops above and below.
    for (var i = -2; i < 3; i++) {
      final lift = 168.0 - 9.0 * i * i;
      p.at(o.cx + i * 44 * u, o.cy - lift * u, i * 14.0, u, () {
        p.leaf(62, 17);
        p.move(0, -74);
        p.trail(3, 4.6, 13);
      });
      p.at(o.cx + i * 38 * u, o.cy + (lift + 2) * u, 180 - i * 12.0, u, () {
        p.leaf(50, 15);
      });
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
  final teeth = 5 + 2 * r.pick(3);
  final grid = 3 + r.pick(3);
  final core = r.pick(3);
  final rays = 12 + 4 * r.pick(3);
  void tile(double w, double h, bool withName) {
    // Diamonds inside diamonds, edged with teeth.
    p.stage('diamond');
    p.diamond(0, 0, w, h, 4);
    p.diamond(0, 0, w * .92, h * .92, 2);
    final n = teeth;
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
    final k = grid;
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
      p.ring(rays, size * .59, 0, () {
        p.m(-size * 1.6 / rays, 0);
        p.l(0, size * .16);
        p.l(size * 1.6 / rays, 0);
        p.z();
        p.line(2);
        p.diamond(0, size * .045, size * .028, size * .038, 0);
      });
      p.circle(size * .4, 2.6);
      if (core == 0) {
        p.ring(8, size * .06, 0, () {
          p.diamond(0, -size * .15, size * .058, size * .15, 2.4);
          p.diamond(0, -size * .15, size * .028, size * .08, 0);
        });
        p.dot(0, 0, size * .045);
      } else if (core == 1) {
        for (final turn in [0.0, 45.0]) {
          p.at(0, 0, turn, 1, () {
            p.m(-size * .23, -size * .23);
            p.l(size * .23, -size * .23);
            p.l(size * .23, size * .23);
            p.l(-size * .23, size * .23);
            p.z();
          });
        }
        p.line(2.8);
        p.ring(8, size * .02, 0, () {
          p.petal(size * .19, size * .045, 'full');
        });
      } else {
        for (var i = -1; i < 2; i++) {
          for (var j = -1; j < 2; j++) {
            p.diamond((i - j) * size * .115, (i + j) * size * .115, size * .1, size * .1, (i + j) % 2 == 0 ? 0 : 2.4);
          }
        }
      }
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
      mandala(p, o.size * (o.id == 'motif' ? .8 : (named ? .92 : .72)), named, true);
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
