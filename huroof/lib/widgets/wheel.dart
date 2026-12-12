import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'backdrop.dart';

/// The circle of letters. Drag across letters to spell a word; lift to submit it.
/// Dragging back onto the previous letter takes the last letter off.
class LetterWheel extends StatefulWidget {
  final List<String> letters;
  final ValueChanged<String> onWord;
  final ValueChanged<String> onChanged;
  final bool haptics;
  const LetterWheel({super.key, required this.letters, required this.onWord, required this.onChanged, this.haptics = true});

  @override
  State<LetterWheel> createState() => LetterWheelState();
}

class LetterWheelState extends State<LetterWheel> {
  final List<int> picked = [];
  Offset? pointer;
  double _size = 0;

  double get _letterRadius => _size * (widget.letters.length <= 5 ? .13 : .115);

  Offset center(int i) {
    final n = widget.letters.length;
    final r = _size / 2 - _letterRadius - _size * .045;
    final a = -pi / 2 + 2 * pi * i / n;
    return Offset(_size / 2 + r * cos(a), _size / 2 + r * sin(a));
  }

  int? _hit(Offset p) {
    for (var i = 0; i < widget.letters.length; i++) {
      if ((center(i) - p).distance <= _letterRadius * 1.08) return i;
    }
    return null;
  }

  String get word => picked.map((i) => widget.letters[i]).join();

  void _touch(Offset p) {
    final i = _hit(p);
    var changed = false;
    if (i != null) {
      if (!picked.contains(i)) {
        picked.add(i);
        changed = true;
      } else if (picked.length >= 2 && picked[picked.length - 2] == i) {
        picked.removeLast();
        changed = true;
      }
    }
    setState(() => pointer = p);
    if (changed) {
      if (widget.haptics) HapticFeedback.selectionClick();
      widget.onChanged(word);
    }
  }

  void _end() {
    final w = word;
    setState(() {
      picked.clear();
      pointer = null;
    });
    widget.onChanged('');
    if (w.isNotEmpty) widget.onWord(w);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        _size = min(c.maxWidth, c.maxHeight);
        final lr = _letterRadius;
        return Center(
          child: SizedBox(
            width: _size,
            height: _size,
            child: Listener(
              key: const Key('wheel'),
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) => _touch(e.localPosition),
              onPointerMove: (e) => _touch(e.localPosition),
              onPointerUp: (_) => _end(),
              onPointerCancel: (_) => _end(),
              child: Stack(children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Palette.cream.withValues(alpha: .93),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 18, offset: const Offset(0, 6))],
                    ),
                  ),
                ),
                Positioned.fill(child: CustomPaint(painter: _Path([for (final i in picked) center(i)], pointer))),
                for (var i = 0; i < widget.letters.length; i++)
                  Positioned(
                    left: center(i).dx - lr,
                    top: center(i).dy - lr,
                    width: lr * 2,
                    height: lr * 2,
                    child: AnimatedContainer(
                      key: Key('letter-$i'),
                      duration: const Duration(milliseconds: 120),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: picked.contains(i) ? Palette.gold : Colors.transparent),
                      alignment: Alignment.center,
                      child: Text(
                        widget.letters[i],
                        style: TextStyle(
                          fontSize: lr * 1.05,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                          color: picked.contains(i) ? Colors.white : Palette.ink,
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        );
      });
}

class _Path extends CustomPainter {
  final List<Offset> points;
  final Offset? pointer;
  _Path(this.points, this.pointer);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final p = Paint()
      ..color = Palette.gold
      ..strokeWidth = size.width * .035
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final q in points.skip(1)) {
      path.lineTo(q.dx, q.dy);
    }
    if (pointer != null) path.lineTo(pointer!.dx, pointer!.dy);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_Path old) => true;
}
