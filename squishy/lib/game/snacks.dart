import 'dart:math';

import 'package:flutter/painting.dart';

/// The colours a snack is drawn in.
class Look {
  final String name;
  final Color? body;
  final Color? shade;
  final Color? trim;
  final bool stars;
  const Look(this.name, {this.body, this.shade, this.trim, this.stars = false});
}

const looks = [
  Look(''),
  Look('الذهبية', body: Color(0xFFFFCB45), shade: Color(0xFFD98E10), trim: Color(0xFFFFF0B8)),
  Look('المجرّة', body: Color(0xFF5B3FA8), shade: Color(0xFF241553), trim: Color(0xFF7DE0F2), stars: true),
];

enum Detail { crimp, sesame, layers, syrup, carved, spots, baklava, wrinkles, bumps, wrapper, spiral, almond, seeds, skin, ring, threads }

class Snack {
  final String id;
  final String name;
  final Color body;
  final Color shade;
  final Color trim;
  final Detail detail;
  final List<Offset> outline;

  /// Seconds the foam takes to rise back.
  final double rise;
  final Offset face;
  const Snack(this.id, this.name, this.body, this.shade, this.trim, this.detail, this.outline, {this.rise = 2.2, this.face = Offset.zero});
}

List<Offset> _polar(double Function(double a) r, {int n = 72, double sx = 1, double sy = 1}) => [
      for (var i = 0; i < n; i++) Offset(cos(i * 2 * pi / n) * r(i * 2 * pi / n) * sx, sin(i * 2 * pi / n) * r(i * 2 * pi / n) * sy),
    ];

/// A polygon with round corners, sampled evenly enough to bend well.
List<Offset> _rounded(List<Offset> corners, double radius) {
  final out = <Offset>[];
  for (var i = 0; i < corners.length; i++) {
    final a = corners[(i - 1 + corners.length) % corners.length];
    final b = corners[i];
    final c = corners[(i + 1) % corners.length];
    final from = b + (a - b) / (a - b).distance * radius;
    final to = b + (c - b) / (c - b).distance * radius;
    for (var k = 0; k <= 8; k++) {
      final t = k / 8;
      out.add(from * ((1 - t) * (1 - t)) + b * (2 * t * (1 - t)) + to * (t * t));
    }
    final next = c + (b - c) / (b - c).distance * radius;
    for (var k = 1; k < 9; k++) {
      out.add(Offset.lerp(to, next, k / 9)!);
    }
  }
  return out;
}

final List<Snack> snacks = [
  Snack('sambousa', 'سمبوسة', const Color(0xFFF3BE6B), const Color(0xFFC57A24), const Color(0xFFFFE2AE), Detail.crimp,
      _rounded(const [Offset(0, -1.02), Offset(1.12, .78), Offset(-1.12, .78)], .46), face: const Offset(0, .26)),
  Snack('butter', 'زبدة', const Color(0xFFFFE27A), const Color(0xFFE9B638), const Color(0xFFFFF6CF), Detail.wrapper,
      _rounded(const [Offset(-1.05, -.62), Offset(1.05, -.62), Offset(1.05, .66), Offset(-1.05, .66)], .3), rise: 3.2, face: const Offset(-.18, .06)),
  Snack('luqaima', 'لقيمة', const Color(0xFFE9A24A), const Color(0xFFA85A17), const Color(0xFF6B3208), Detail.syrup, _polar((a) => .92 + .02 * sin(a * 3)), rise: 1.7,
      face: const Offset(0, .18)),
  Snack('qatayef', 'قطايف', const Color(0xFFEDC184), const Color(0xFFB87A3A), const Color(0xFFFFF4DC), Detail.threads,
      _rounded(const [Offset(-1.1, .42), Offset(-.92, -.36), Offset(-.36, -.82), Offset(.36, -.82), Offset(.92, -.36), Offset(1.1, .42), Offset(.5, .66), Offset(-.5, .66)], .26),
      face: const Offset(0, -.04)),
  Snack('kunafa', 'كنافة', const Color(0xFFF08A2C), const Color(0xFFB9530E), const Color(0xFFFFF7E6), Detail.layers,
      _rounded(const [Offset(-.95, -.82), Offset(.95, -.82), Offset(.95, .82), Offset(-.95, .82)], .26), rise: 2.8, face: const Offset(0, .12)),
  Snack('maamoul', 'معمول', const Color(0xFFF7E0B8), const Color(0xFFCFA566), const Color(0xFFFFFAF0), Detail.carved, _polar((a) => .93 + .045 * cos(a * 14)),
      face: const Offset(0, .06)),
  Snack('falafel', 'طعمية', const Color(0xFF9C8A3E), const Color(0xFF5B4A17), const Color(0xFFF6E7B8), Detail.bumps, _polar((a) => .9 + .03 * sin(a * 9) + .025 * cos(a * 13 + 1)), rise: 1.8),
  Snack('basbousa', 'بسبوسة', const Color(0xFFE8A93F), const Color(0xFFA96A12), const Color(0xFFFFF0D6), Detail.almond,
      _rounded(const [Offset(-.9, -.86), Offset(.9, -.86), Offset(.9, .86), Offset(-.9, .86)], .2), rise: 2.6, face: const Offset(0, .36)),
  Snack('bread', 'رغيف بلدي', const Color(0xFFE3B778), const Color(0xFFA9743A), const Color(0xFF8A5520), Detail.spots, _polar((a) => 1.0 + .015 * sin(a * 5), sy: .84), rise: 1.5),
  Snack('baklava', 'بقلاوة', const Color(0xFFE6A03C), const Color(0xFF9E5D14), const Color(0xFF7DB04A), Detail.baklava,
      _rounded(const [Offset(0, -.94), Offset(1.14, 0), Offset(0, .94), Offset(-1.14, 0)], .26), rise: 2.4, face: const Offset(0, .14)),
  Snack('date', 'تمرة', const Color(0xFF8A4A22), const Color(0xFF4A210A), const Color(0xFFC98855), Detail.wrinkles, _polar((a) => 1.0 - .04 * cos(a * 2), sy: .66), rise: 3),
  Snack('kibbeh', 'كبة', const Color(0xFFB4713A), const Color(0xFF6F3C14), const Color(0xFFE9B27A), Detail.sesame,
      _rounded(const [Offset(-1.2, 0), Offset(-.42, -.66), Offset(.42, -.66), Offset(1.2, 0), Offset(.42, .66), Offset(-.42, .66)], .34)),
  Snack('simit', 'سميط', const Color(0xFFD98C3A), const Color(0xFF94540F), const Color(0xFFFFEFC7), Detail.ring, _polar((a) => 1.0), rise: 1.6, face: const Offset(0, .66)),
  Snack('mushabak', 'مشبك', const Color(0xFFFF9A2E), const Color(0xFFC85A05), const Color(0xFFFFD58A), Detail.spiral, _polar((a) => .95 + .02 * cos(a * 7)), rise: 1.9),
  Snack('watermelon', 'بطيخة', const Color(0xFFF2525A), const Color(0xFFC42B3C), const Color(0xFF2F9E57), Detail.seeds,
      _rounded(const [Offset(-1.12, -.5), Offset(1.12, -.5), Offset(.86, .3), Offset(.34, .74), Offset(-.34, .74), Offset(-.86, .3)], .22), face: const Offset(0, -.06)),
  Snack('batata', 'بطاطا', const Color(0xFFC96A4A), const Color(0xFF7E3322), const Color(0xFFFFB155), Detail.skin, _polar((a) => 1.0 + .07 * cos(a * 2) + .03 * sin(a * 3), sy: .72), rise: 2.9),
];
