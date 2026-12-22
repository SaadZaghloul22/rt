import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

/// One real bead colour of a brand.
class Bead {
  final String code, name;
  final int rgb;

  /// Glitter, see-through and glowing beads: never chosen automatically.
  final bool special;
  final List<double> lab;
  Bead(this.code, this.name, this.rgb, this.special) : lab = labOf(_lin((rgb >> 16) & 255), _lin((rgb >> 8) & 255), _lin(rgb & 255));

  /// The part of the code that fits on a bead: "80-15179" becomes "179".
  String get short {
    final c = code.startsWith('80-') ? code.substring(3) : code;
    return c.length > 3 ? c.substring(c.length - 3) : c;
  }
}

class Brand {
  final String id, name;

  /// Distance between two pegs in millimetres.
  final double pitch;
  final List<Bead> beads;
  final _near = <int, int>{};
  Brand(this.id, this.name, this.pitch, this.beads);

  /// The closest ordinary bead to a colour.
  int nearestRgb(int rgb) => _near.putIfAbsent(rgb, () => nearest(labOf(_lin((rgb >> 16) & 255), _lin((rgb >> 8) & 255), _lin(rgb & 255))));

  int nearest(List<double> lab, [Iterable<int>? among]) {
    var best = 0;
    var d = double.infinity;
    for (final i in among ?? Iterable<int>.generate(beads.length)) {
      if (among == null && beads[i].special) continue;
      final e = apart(lab, beads[i].lab);
      if (e < d) {
        d = e;
        best = i;
      }
    }
    return best;
  }
}

/// Dimensions of a standard square pegboard.
const peg = 29;

List<Brand> parseBrands(String text) {
  final out = <Brand>[];
  for (final line in text.split('\n')) {
    if (line.isEmpty || line.startsWith(';')) continue;
    if (line.startsWith('# ')) {
      final p = line.substring(2).split('|');
      out.add(Brand(p[0], p[1], double.parse(p[2]), []));
    } else {
      final special = line.startsWith('*');
      final p = (special ? line.substring(1) : line).split('|');
      out.last.beads.add(Bead(p[0], p[1], int.parse(p[2], radix: 16), special));
    }
  }
  return out;
}

Future<List<Brand>> loadBrands() async => parseBrands(await rootBundle.loadString('assets/data/beads.txt'));

final _table = [for (var i = 0; i < 256; i++) i <= 10 ? i / 255 / 12.92 : pow((i / 255 + .055) / 1.055, 2.4).toDouble()];
double _lin(int v) => _table[v];
double linear(int v) => _table[v];

/// CIE Lab (D65) from linear light.
List<double> labOf(double r, double g, double b) {
  double f(double t) => t > .008856451679 ? pow(t, 1 / 3).toDouble() : 7.787037 * t + 16 / 116;
  final x = f((.4124564 * r + .3575761 * g + .1804375 * b) / .95047);
  final y = f(.2126729 * r + .7151522 * g + .0721750 * b);
  final z = f((.0193339 * r + .1191920 * g + .9503041 * b) / 1.08883);
  return [116 * y - 16, 500 * (x - y), 200 * (y - z)];
}

/// How different two colours look (CIEDE2000).
double apart(List<double> p, List<double> q) {
  final c1 = sqrt(p[1] * p[1] + p[2] * p[2]), c2 = sqrt(q[1] * q[1] + q[2] * q[2]);
  final m7 = pow((c1 + c2) / 2, 7).toDouble();
  final g = .5 * (1 - sqrt(m7 / (m7 + 6103515625)));
  final a1 = p[1] * (1 + g), a2 = q[1] * (1 + g);
  final d1 = sqrt(a1 * a1 + p[2] * p[2]), d2 = sqrt(a2 * a2 + q[2] * q[2]);
  double angle(double b, double a) {
    if (a == 0 && b == 0) return 0;
    final h = atan2(b, a);
    return h < 0 ? h + 2 * pi : h;
  }

  final h1 = angle(p[2], a1), h2 = angle(q[2], a2);
  final dl = q[0] - p[0], dc = d2 - d1;
  var dh = d1 * d2 == 0 ? 0.0 : h2 - h1;
  if (dh > pi) dh -= 2 * pi;
  if (dh < -pi) dh += 2 * pi;
  final dH = 2 * sqrt(d1 * d2) * sin(dh / 2);
  final l = (p[0] + q[0]) / 2, c = (d1 + d2) / 2;
  final h = d1 * d2 == 0 ? h1 + h2 : ((h1 - h2).abs() <= pi ? (h1 + h2) / 2 : (h1 + h2 + (h1 + h2 < 2 * pi ? 2 * pi : -2 * pi)) / 2);
  final t = 1 - .17 * cos(h - pi / 6) + .24 * cos(2 * h) + .32 * cos(3 * h + pi / 30) - .2 * cos(4 * h - 63 * pi / 180);
  final sl = 1 + .015 * (l - 50) * (l - 50) / sqrt(20 + (l - 50) * (l - 50)), sc = 1 + .045 * c, sh = 1 + .015 * c * t;
  final c7 = pow(c, 7).toDouble();
  final turn = (h * 180 / pi - 275) / 25;
  final rt = -2 * sqrt(c7 / (c7 + 6103515625)) * sin(pi / 3 * exp(-turn * turn));
  final x = dl / sl, y = dc / sc, z = dH / sh;
  return sqrt(max(0, x * x + y * y + z * z + rt * y * z));
}
