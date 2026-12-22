import 'package:flutter/material.dart';

/// Seven-segment digits, like the glass of an air conditioner remote.
class SegmentText extends StatelessWidget {
  final String text;
  final double height;
  final Color color;
  final Color ghost;
  const SegmentText(this.text, {super.key, required this.height, required this.color, required this.ghost});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(text.length * height * .62, height), painter: _Segments(text, color, ghost));
}

class _Segments extends CustomPainter {
  final String text;
  final Color color;
  final Color ghost;
  _Segments(this.text, this.color, this.ghost);

  // a b c d e f g
  static const _on = {
    '0': 'abcdef', '1': 'bc', '2': 'abged', '3': 'abgcd', '4': 'fgbc', //
    '5': 'afgcd', '6': 'afgedc', '7': 'abc', '8': 'abcdefg', '9': 'abcdfg', '-': 'g',
  };

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height, step = h * .62, w = h * .46, t = h * .095;
    canvas.translate(0, 0);
    for (var i = 0; i < text.length; i++) {
      final x = i * step + (step - w) / 2 + h * .03;
      final lit = _on[text[i]] ?? '';
      void segment(String name, Offset a, Offset b) => canvas.drawLine(
            a + Offset(x, 0),
            b + Offset(x, 0),
            Paint()
              ..color = lit.contains(name) ? color : ghost
              ..strokeWidth = t
              ..strokeCap = StrokeCap.round,
          );
      final top = t, mid = h / 2, bottom = h - t, gap = t * .95;
      segment('a', Offset(gap, top), Offset(w - gap, top));
      segment('g', Offset(gap, mid), Offset(w - gap, mid));
      segment('d', Offset(gap, bottom), Offset(w - gap, bottom));
      segment('f', Offset(0, top + gap), Offset(0, mid - gap));
      segment('b', Offset(w, top + gap), Offset(w, mid - gap));
      segment('e', Offset(0, mid + gap), Offset(0, bottom - gap));
      segment('c', Offset(w, mid + gap), Offset(w, bottom - gap));
    }
  }

  @override
  bool shouldRepaint(_Segments old) => old.text != text || old.color != color || old.ghost != ghost;
}
