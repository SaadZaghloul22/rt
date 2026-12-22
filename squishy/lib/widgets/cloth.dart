import 'package:flutter/material.dart';

import '../game/shelf.dart';
import '../game/snacks.dart';

const ink = Color(0xFF4A2114);
const cream = Color(0xFFFFF6EA);

/// A checked tablecloth tinted by the snack that lies on it.
class Cloth extends StatelessWidget {
  final Piece piece;
  final Widget child;
  const Cloth({super.key, required this.piece, required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: looks[piece.look].body ?? piece.snack.body),
        duration: const Duration(milliseconds: 400),
        builder: (_, c, child) => CustomPaint(painter: _Checks(c ?? piece.snack.body), child: child),
        child: child,
      );
}

class _Checks extends CustomPainter {
  final Color color;
  _Checks(this.color);

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = cream);
    final stripe = Paint()..color = color.withValues(alpha: .16);
    const w = 34.0;
    for (var x = -w / 2; x < s.width; x += w * 2) {
      canvas.drawRect(Rect.fromLTWH(x, 0, w, s.height), stripe);
    }
    for (var y = 0.0; y < s.height; y += w * 2) {
      canvas.drawRect(Rect.fromLTWH(0, y, s.width, w), stripe);
    }
  }

  @override
  bool shouldRepaint(_Checks old) => old.color != color;
}

/// The snack's plate.
class PlatePainter extends CustomPainter {
  const PlatePainter();

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.shortestSide * .485;
    canvas.drawCircle(
      c + Offset(0, r * .05),
      r,
      Paint()
        ..color = const Color(0x30000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .05),
    );
    canvas.drawCircle(c, r, Paint()..color = Colors.white);
    canvas.drawCircle(
      c,
      r * .93,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .022
        ..color = const Color(0xFF2E7FA8),
    );
    canvas.drawCircle(c, r * .82, Paint()..color = const Color(0xFFF5F1EA));
  }

  @override
  bool shouldRepaint(PlatePainter old) => false;
}
