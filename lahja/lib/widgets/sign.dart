import 'package:flutter/material.dart';

class Tones {
  static const sand = Color(0xFFFBF4E6);
  static const asphalt = Color(0xFF2B2F36);
  static const line = Color(0xFFF5B73B);
  static const ink = Color(0xFF22262C);
  static const ok = Color(0xFF1E8E5A);
  static const bad = Color(0xFFC6393F);
}

/// A road sign: flat colour with the white line running just inside the edge.
class RoadSign extends StatelessWidget {
  final Color color;
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  const RoadSign({super.key, required this.color, required this.child, this.padding = const EdgeInsets.all(14), this.radius = 18});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 4))],
        ),
        child: Container(
          margin: const EdgeInsets.all(5),
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius - 5),
            border: Border.all(color: Colors.white, width: 2.5),
          ),
          child: child,
        ),
      );
}

/// A strip of road with a dashed centre line; [progress] drives a marker along it.
class RoadStrip extends StatelessWidget {
  final double? progress;
  final double height;
  const RoadStrip({super.key, this.progress, this.height = 34});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: progress ?? 0),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
        builder: (_, v, _) => CustomPaint(
          size: Size(double.infinity, height),
          painter: _Road(progress == null ? null : v, Directionality.of(context) == TextDirection.rtl),
        ),
      );
}

class _Road extends CustomPainter {
  final double? progress;
  final bool rtl;
  _Road(this.progress, this.rtl);

  @override
  void paint(Canvas canvas, Size s) {
    canvas.clipRect(Offset.zero & s);
    canvas.drawRect(Offset.zero & s, Paint()..color = Tones.asphalt);
    final edge = Paint()..color = const Color(0xFFE9E4D8);
    canvas.drawRect(Rect.fromLTWH(0, 3, s.width, 2), edge);
    canvas.drawRect(Rect.fromLTWH(0, s.height - 5, s.width, 2), edge);
    final dash = Paint()..color = Tones.line;
    for (double x = 8; x < s.width; x += 34) {
      canvas.drawRect(Rect.fromLTWH(x, s.height / 2 - 1.5, 18, 3), dash);
    }
    final p = progress;
    if (p == null) return;
    final w = s.height * 1.15;
    final travel = (s.width - w - 16) * p + 8;
    final left = rtl ? s.width - travel - w : travel;
    canvas.save();
    canvas.translate(left, s.height * .2);
    if (!rtl) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    _car(canvas, Size(w, s.height * .6));
    canvas.restore();
  }

  /// A small microbus heading left.
  void _car(Canvas c, Size s) {
    final body = Paint()..color = Colors.white;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, s.width, s.height * .82), const Radius.circular(4)), body);
    c.drawRect(Rect.fromLTWH(0, s.height * .5, s.width, s.height * .14), Paint()..color = const Color(0xFF1677B8));
    final glass = Paint()..color = const Color(0xFF7FB6D6);
    for (final x in [.08, .38, .68]) {
      c.drawRect(Rect.fromLTWH(s.width * x, s.height * .13, s.width * .23, s.height * .28), glass);
    }
    final wheel = Paint()..color = const Color(0xFF111318);
    c.drawCircle(Offset(s.width * .22, s.height * .84), s.height * .17, wheel);
    c.drawCircle(Offset(s.width * .78, s.height * .84), s.height * .17, wheel);
  }

  @override
  bool shouldRepaint(_Road old) => old.progress != progress || old.rtl != rtl;
}
