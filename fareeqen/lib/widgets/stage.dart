import 'dart:math';

import 'package:flutter/material.dart';

class Tones {
  static const night = Color(0xFF241038);
  static const deep = Color(0xFF3B1B5C);
  static const teamA = Color(0xFFF28C38);
  static const teamB = Color(0xFF23B5A8);
  static const gold = Color(0xFFFFC24B);
  static const paper = Color(0xFFFFF7EA);
  static const ink = Color(0xFF22162E);
}

/// The studio: two spotlights, one in each team's colour, crossing behind the content.
class Stage extends StatelessWidget {
  final Widget child;

  /// 0 or 1 lights that team's side up; null keeps both even.
  final int? lit;
  const Stage({super.key, required this.child, this.lit});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: lit == null ? .5 : lit!.toDouble()),
        duration: const Duration(milliseconds: 450),
        builder: (_, v, c) => CustomPaint(painter: _Lights(v, Directionality.of(context) == TextDirection.rtl), child: c),
        child: child,
      );
}

class _Lights extends CustomPainter {
  final double side;
  final bool rtl;
  _Lights(this.side, this.rtl);

  @override
  void paint(Canvas canvas, Size s) {
    final all = Offset.zero & s;
    canvas.clipRect(all);
    canvas.drawRect(
      all,
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Tones.deep, Tones.night]).createShader(all),
    );
    for (final (team, color) in [(0, Tones.teamA), (1, Tones.teamB)]) {
      final strength = .1 + .28 * (team == 0 ? 1 - side : side);
      final onRight = rtl == (team == 0);
      final x = onRight ? s.width : 0.0;
      final aim = onRight ? s.width * .1 : s.width * .9;
      final beam = Path()
        ..moveTo(x, -30)
        ..lineTo(aim - s.width * .42, s.height * .8)
        ..lineTo(aim + s.width * .42, s.height * .8)
        ..close();
      canvas.drawPath(
        beam,
        Paint()
          ..shader = RadialGradient(
            center: Alignment(onRight ? 1 : -1, -1),
            radius: 1.5,
            colors: [color.withValues(alpha: strength), color.withValues(alpha: 0)],
          ).createShader(all),
      );
    }
    // The floor.
    final floor = Rect.fromCenter(center: Offset(s.width / 2, s.height + 30), width: s.width * 1.5, height: max(150, s.height * .24));
    canvas.drawOval(floor, Paint()..color = const Color(0x33000000));
  }

  @override
  bool shouldRepaint(_Lights old) => old.side != side || old.rtl != rtl;
}

/// The countdown ring on the question screen.
class CountdownRing extends StatelessWidget {
  final int left;
  final int total;
  const CountdownRing({super.key, required this.left, required this.total});

  @override
  Widget build(BuildContext context) {
    final hurry = left <= 10;
    return SizedBox.square(
      dimension: 66,
      child: Stack(alignment: Alignment.center, children: [
        SizedBox.square(
          dimension: 60,
          child: CircularProgressIndicator(
            value: left / total,
            strokeWidth: 6,
            strokeCap: StrokeCap.round,
            color: hurry ? const Color(0xFFFF6B5E) : Tones.gold,
            backgroundColor: Colors.white24,
          ),
        ),
        Text('$left', key: const Key('left'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
      ]),
    );
  }
}
