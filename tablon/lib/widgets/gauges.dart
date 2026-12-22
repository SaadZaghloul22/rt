import 'dart:math';

import 'package:flutter/material.dart';

import '../sim/cluster.dart';
import 'lamp_icon.dart';

/// The colour set of the dials.
class DialStyle {
  final String name;
  final Color mark;
  final Color needle;
  final Color ring;
  const DialStyle(this.name, this.mark, this.needle, this.ring);

  static const all = [
    DialStyle('كلاسيك', Color(0xFFF1F4F8), Color(0xFFFF4B3E), Color(0xFF364152)),
    DialStyle('رياضي', Color(0xFFFFB020), Color(0xFFFFE3A8), Color(0xFF6B3A12)),
    DialStyle('ليلي', Color(0xFF7CC7FF), Color(0xFFFFFFFF), Color(0xFF173A5E)),
  ];
}

class DialsPainter extends CustomPainter {
  final Cluster car;
  final DialStyle style;
  DialsPainter(this.car, this.style) : super(repaint: car);

  static const _from = pi * .75;
  static const _sweep = pi * 1.5;

  @override
  void paint(Canvas canvas, Size s) {
    final r = min(s.width * .247, s.height * .47);
    final on = car.power != Power.off;
    final cy = s.height * .5;
    _dial(canvas, Offset(r + 4, cy), r, car.rpm / 1000, 8, 1, on, red: 6.5, caption: 'x1000 rpm');
    _dial(canvas, Offset(s.width - r - 4, cy), r, car.speed, 240, 20, on, caption: 'km/h');
    final x = s.width / 2;
    final gap = s.width - 4 * r - 8;
    _bar(canvas, Rect.fromCenter(center: Offset(x, cy + r * .78), width: max(54, gap * .94), height: 7), car.fuel, on, 'E', 'F', lowRed: true);
    _bar(canvas, Rect.fromCenter(center: Offset(x, cy - r * .66), width: max(54, gap * .94), height: 7), car.temp, on, 'C', 'H', lowRed: false);
    _text(canvas, on ? car.gear.label : '', Offset(x, cy - r * .2), r * .5, style.mark, FontWeight.w800);
    if (on && car.gear == Gear.d && car.running) _text(canvas, '${car.step}', Offset(x + r * .27, cy - r * .06), r * .2, Tones.soft, FontWeight.w700);
    if (on) _text(canvas, car.km.toStringAsFixed(0), Offset(x, cy + r * .28), r * .165, Tones.soft, FontWeight.w600);
  }

  void _dial(Canvas canvas, Offset c, double r, double value, double top, double every, bool on, {double? red, required String caption}) {
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF10151D));
    canvas.drawCircle(
      c,
      r - 1.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = style.ring,
    );
    final mark = on ? style.mark : const Color(0xFF4A5463);
    final minor = every / 2;
    for (var k = 0; k * minor <= top + .001; k++) {
      final v = k * minor;
      final major = k.isEven;
      final a = _from + _sweep * v / top;
      final dir = Offset(cos(a), sin(a));
      final hot = red != null && v >= red;
      canvas.drawLine(
        c + dir * (r * .9),
        c + dir * (r * (major ? .77 : .83)),
        Paint()
          ..color = hot ? const Color(0xFFFF4B3E) : mark
          ..strokeWidth = major ? 2.4 : 1.3
          ..strokeCap = StrokeCap.round,
      );
      final label = top > 100 ? v % 40 == 0 : major;
      if (label) _text(canvas, v.toStringAsFixed(0), c + dir * (r * .61), r * .17, hot ? const Color(0xFFFF4B3E) : mark, FontWeight.w700);
    }
    _text(canvas, caption, c + Offset(0, r * .74), r * .125, Tones.soft, FontWeight.w600);
    if (on) {
      final shown = top > 100 ? value.round() : (value * 20).round() * 50;
      _text(canvas, '$shown', c + Offset(0, r * .4), r * .24, style.mark, FontWeight.w800);
    }
    final a = _from + _sweep * (value / top).clamp(0, 1.02);
    final dir = Offset(cos(a), sin(a));
    final side = Offset(-dir.dy, dir.dx);
    final needle = Path()
      ..moveTo((c + dir * (r * .82)).dx, (c + dir * (r * .82)).dy)
      ..lineTo((c - dir * (r * .14) + side * (r * .045)).dx, (c - dir * (r * .14) + side * (r * .045)).dy)
      ..lineTo((c - dir * (r * .14) - side * (r * .045)).dx, (c - dir * (r * .14) - side * (r * .045)).dy)
      ..close();
    canvas.drawPath(needle, Paint()..color = on ? style.needle : const Color(0xFF7A3B37));
    canvas.drawCircle(c, r * .1, Paint()..color = const Color(0xFF2A3340));
    canvas.drawCircle(c, r * .045, Paint()..color = const Color(0xFF0B0E13));
  }

  void _bar(Canvas canvas, Rect box, double value, bool on, String a, String b, {required bool lowRed}) {
    final bad = lowRed ? value < .12 : value > .85;
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(4)), Paint()..color = const Color(0xFF242C38));
    if (on) {
      final fill = Rect.fromLTWH(box.left, box.top, box.width * value.clamp(0, 1), box.height);
      canvas.drawRRect(RRect.fromRectAndRadius(fill, const Radius.circular(4)), Paint()..color = bad ? const Color(0xFFFF4B3E) : style.mark);
    }
    _text(canvas, a, Offset(box.left + 5, box.bottom + 9), 11, Tones.soft, FontWeight.w700);
    _text(canvas, b, Offset(box.right - 5, box.bottom + 9), 11, Tones.soft, FontWeight.w700);
  }

  void _text(Canvas canvas, String t, Offset center, double size, Color color, FontWeight w) {
    if (t.isEmpty) return;
    final p = TextPainter(
      text: TextSpan(text: t, style: TextStyle(fontFamily: 'Cairo', fontSize: size, height: 1.1, fontWeight: w, color: color)),
      textDirection: TextDirection.ltr,
    )..layout();
    p.paint(canvas, center - Offset(p.width / 2, p.height / 2));
    p.dispose();
  }

  @override
  bool shouldRepaint(DialsPainter old) => old.car != car || old.style != style;
}
