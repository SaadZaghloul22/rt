import 'dart:math';

import 'package:flutter/material.dart';

import '../game/data.dart';

class Palette {
  static const gold = Color(0xFFF5B73B);
  static const goldDeep = Color(0xFFD9922A);
  static const cream = Color(0xFFFFF6E6);
  static const ink = Color(0xFF2E1A6B);
  static const ok = Color(0xFF3BB273);
  static const bad = Color(0xFFE0525C);
}

/// The chapter's sky with a simple landscape at the bottom.
class Backdrop extends StatelessWidget {
  final Chapter chapter;
  final Widget child;
  const Backdrop({super.key, required this.chapter, required this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: chapter.sky),
        ),
        child: CustomPaint(painter: _Landscape(chapter.motif, chapter.sky.last), child: child),
      );
}

class _Landscape extends CustomPainter {
  final Motif motif;
  final Color base;
  _Landscape(this.motif, this.base);

  @override
  void paint(Canvas canvas, Size s) {
    final shade = Paint()..color = Colors.black.withValues(alpha: .16);
    final light = Paint()..color = Colors.white.withValues(alpha: .07);
    final rnd = Random(motif.index + 3);
    // A few soft stars or specks in every sky.
    final speck = Paint()..color = Colors.white.withValues(alpha: motif == Motif.stars ? .55 : .12);
    for (var i = 0; i < (motif == Motif.stars ? 70 : 18); i++) {
      canvas.drawCircle(Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height * .55), rnd.nextDouble() * 1.6 + .4, speck);
    }
    final h = s.height;
    final w = s.width;
    switch (motif) {
      case Motif.dunes:
        for (var k = 0; k < 3; k++) {
          final y = h * (.72 + k * .09);
          final p = Path()..moveTo(0, y);
          for (double x = 0; x <= w; x += 8) {
            p.lineTo(x, y - sin(x / w * pi * (1.3 + k * .4) + k) * h * .045);
          }
          p
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close();
          canvas.drawPath(p, k.isEven ? shade : light);
        }
      case Motif.waves:
        for (var k = 0; k < 4; k++) {
          final y = h * (.74 + k * .065);
          final p = Path()..moveTo(0, y);
          for (double x = 0; x <= w; x += 6) {
            p.lineTo(x, y + sin(x / 38 + k * 1.7) * 6);
          }
          p
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close();
          canvas.drawPath(p, k.isEven ? shade : light);
        }
      case Motif.stars:
        canvas.drawCircle(Offset(w * .8, h * .12), 26, Paint()..color = Colors.white.withValues(alpha: .2));
        canvas.drawCircle(Offset(w * .8 + 10, h * .12 - 6), 22, Paint()..color = base.withValues(alpha: .9));
        final p = Path()..moveTo(0, h * .86);
        for (double x = 0; x <= w; x += 8) {
          p.lineTo(x, h * .86 - sin(x / w * pi * 1.2) * h * .04);
        }
        p
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(p, shade);
      case Motif.hills:
        for (var k = 0; k < 2; k++) {
          final p = Path()..moveTo(0, h);
          final peaks = 3 + k;
          for (var i = 0; i <= peaks; i++) {
            final x = w * i / peaks;
            p.lineTo(x - w / peaks / 2, h * (.66 + k * .1) + (i.isEven ? 0 : h * .05));
            p.lineTo(x, h * (.78 + k * .06));
          }
          p
            ..lineTo(w, h)
            ..close();
          canvas.drawPath(p, k == 0 ? light : shade);
        }
      case Motif.palms:
        final ground = Path()..moveTo(0, h * .88);
        for (double x = 0; x <= w; x += 8) {
          ground.lineTo(x, h * .88 - sin(x / w * pi) * h * .03);
        }
        ground
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(ground, shade);
        for (final (fx, scale) in [(.12, 1.0), (.88, .85), (.72, .6)]) {
          final x = w * fx;
          final top = h * (.86 - .16 * scale);
          final trunk = Paint()
            ..color = Colors.black.withValues(alpha: .2)
            ..strokeWidth = 6 * scale
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(Offset(x, h * .88), Offset(x + 8 * scale, top), trunk);
          final leaf = Paint()
            ..color = Colors.black.withValues(alpha: .2)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5 * scale
            ..strokeCap = StrokeCap.round;
          for (final a in [-2.6, -2.1, -1.0, -0.5, -1.6]) {
            final end = Offset(x + 8 * scale + cos(a) * 36 * scale, top + sin(a) * 22 * scale + 14 * scale);
            final path = Path()
              ..moveTo(x + 8 * scale, top)
              ..quadraticBezierTo(x + 8 * scale + cos(a) * 20 * scale, top + sin(a) * 26 * scale, end.dx, end.dy);
            canvas.drawPath(path, leaf);
          }
        }
      case Motif.city:
        var x = 0.0;
        while (x < w) {
          final bw = 22 + rnd.nextDouble() * 30;
          final bh = h * (.08 + rnd.nextDouble() * .14);
          canvas.drawRect(Rect.fromLTWH(x, h - bh - h * .02, bw - 3, bh + h * .02), shade);
          if (rnd.nextBool()) {
            canvas.drawCircle(Offset(x + bw / 2, h - bh - h * .02), bw / 3, shade);
          }
          x += bw;
        }
    }
  }

  @override
  bool shouldRepaint(_Landscape old) => old.motif != motif || old.base != base;
}

/// The coin counter shown at the top of the screens.
class CoinPill extends StatelessWidget {
  final int coins;
  const CoinPill(this.coins, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('coins'),
        padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .25), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('$coins', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(width: 6),
          Container(
            width: 24,
            height: 24,
            decoration: const BoxDecoration(color: Palette.gold, shape: BoxShape.circle),
            child: const Icon(Icons.star_rounded, size: 17, color: Colors.white),
          ),
        ]),
      );
}
