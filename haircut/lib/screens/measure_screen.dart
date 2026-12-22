import 'dart:math';

import 'package:flutter/material.dart';

import '../data/shapes.dart';
import '../services/face_reader.dart';
import '../widgets/common.dart';
import '../widgets/portrait.dart';

/// The photo with four lines on it. Dragging any end corrects what the detector guessed.
class MeasureScreen extends StatefulWidget {
  final ImageProvider photo;
  final Size size;
  final FaceFound found;
  final Person person;
  const MeasureScreen({super.key, required this.photo, required this.size, required this.found, required this.person});

  @override
  State<MeasureScreen> createState() => _MeasureScreenState();
}

enum _Grip { top, chin, foreheadL, foreheadR, cheekL, cheekR, jawL, jawR }

class _MeasureScreenState extends State<MeasureScreen> {
  late FaceLines _l = widget.found.lines;
  _Grip? _held;

  FaceMeasures get _measures => FaceMeasures(
        length: _l.height * widget.size.height,
        forehead: (_l.foreheadR - _l.foreheadL) * widget.size.width,
        cheeks: (_l.cheekR - _l.cheekL) * widget.size.width,
        jaw: (_l.jawR - _l.jawL) * widget.size.width,
      );

  double get _midX => (_l.cheekL + _l.cheekR) / 2;

  Map<_Grip, Offset> get _points => {
        _Grip.top: Offset(_midX, _l.top),
        _Grip.chin: Offset(_midX, _l.chin),
        _Grip.foreheadL: Offset(_l.foreheadL, _l.foreheadY),
        _Grip.foreheadR: Offset(_l.foreheadR, _l.foreheadY),
        _Grip.cheekL: Offset(_l.cheekL, _l.cheekY),
        _Grip.cheekR: Offset(_l.cheekR, _l.cheekY),
        _Grip.jawL: Offset(_l.jawL, _l.jawY),
        _Grip.jawR: Offset(_l.jawR, _l.jawY),
      };

  void _grab(Offset at, Size box) {
    _Grip? best;
    var near = 54.0;
    for (final e in _points.entries) {
      final d = (Offset(e.value.dx * box.width, e.value.dy * box.height) - at).distance;
      if (d < near) {
        near = d;
        best = e.key;
      }
    }
    setState(() => _held = best);
  }

  void _drag(Offset delta, Size box) {
    final dx = delta.dx / box.width, dy = delta.dy / box.height;
    const gap = .06;
    setState(() {
      _l = switch (_held) {
        _Grip.top => _l.copyWith(top: (_l.top + dy).clamp(0, _l.chin - .15)),
        _Grip.chin => _l.copyWith(chin: (_l.chin + dy).clamp(_l.top + .15, 1)),
        _Grip.foreheadL => _l.copyWith(foreheadL: (_l.foreheadL + dx).clamp(0, _l.foreheadR - gap)),
        _Grip.foreheadR => _l.copyWith(foreheadR: (_l.foreheadR + dx).clamp(_l.foreheadL + gap, 1)),
        _Grip.cheekL => _l.copyWith(cheekL: (_l.cheekL + dx).clamp(0, _l.cheekR - gap)),
        _Grip.cheekR => _l.copyWith(cheekR: (_l.cheekR + dx).clamp(_l.cheekL + gap, 1)),
        _Grip.jawL => _l.copyWith(jawL: (_l.jawL + dx).clamp(0, _l.jawR - gap)),
        _Grip.jawR => _l.copyWith(jawR: (_l.jawR + dx).clamp(_l.jawL + gap, 1)),
        null => _l,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final shape = _measures.shape;
    return Scaffold(
      backgroundColor: Shop.cream,
      appBar: AppBar(backgroundColor: Shop.cream, title: const Text('ظبّط الخطوط على وشك')),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
            child: Text(
              !widget.found.detected
                  ? 'ملقيناش وش واضح في الصورة. حط الخطوط بإيدك: منبت الشعر، الدقن، وعرض الجبهة والخدود والفك.'
                  : widget.found.turned
                      ? 'وشك مايل شوية في الصورة. الأحسن صورة وإنت باصص قدام، أو ظبّط النقط بإيدك.'
                      : 'اسحب أي نقطة لو مش في مكانها. أهم واحدة اللي فوق: خليها عند منبت الشعر.',
              key: const Key('advice'),
              style: const TextStyle(fontSize: 15, height: 1.5, color: Shop.ink),
            ),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: AspectRatio(
                  aspectRatio: widget.size.width / widget.size.height,
                  child: LayoutBuilder(
                    builder: (context, c) => GestureDetector(
                      key: const Key('photo'),
                      onPanDown: (d) => _grab(d.localPosition, c.biggest),
                      onPanUpdate: (d) => _drag(d.delta, c.biggest),
                      onPanEnd: (_) => setState(() => _held = null),
                      onPanCancel: () => setState(() => _held = null),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Stack(fit: StackFit.expand, children: [
                          Image(image: widget.photo, fit: BoxFit.fill, gaplessPlayback: true),
                          CustomPaint(painter: _Lines(_points, _held)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Row(children: [
              SizedBox(width: 62, height: 78, child: CustomPaint(painter: Portrait(shape, widget.person, plain: true))),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('الأقرب لوشك', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF5B6B7E))),
                  Text(shape.label, key: const Key('guess'), style: const TextStyle(fontSize: 23, height: 1.3, fontWeight: FontWeight.w800, color: Shop.ink)),
                ]),
              ),
              FilledButton(
                key: const Key('done'),
                style: FilledButton.styleFrom(backgroundColor: Shop.red, foregroundColor: Colors.white),
                onPressed: () => Navigator.of(context).pop(shape),
                child: const Text('شوف القصات'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Lines extends CustomPainter {
  final Map<_Grip, Offset> points;
  final _Grip? held;
  _Lines(this.points, this.held);

  @override
  void paint(Canvas canvas, Size s) {
    Offset at(_Grip g) => Offset(points[g]!.dx * s.width, points[g]!.dy * s.height);
    for (final (a, b) in [(_Grip.top, _Grip.chin), (_Grip.foreheadL, _Grip.foreheadR), (_Grip.cheekL, _Grip.cheekR), (_Grip.jawL, _Grip.jawR)]) {
      canvas.drawLine(
          at(a),
          at(b),
          Paint()
            ..color = Colors.black45
            ..strokeWidth = 5);
      canvas.drawLine(
          at(a),
          at(b),
          Paint()
            ..color = a == _Grip.top ? const Color(0xFFFFD166) : Colors.white
            ..strokeWidth = 2.5);
    }
    for (final g in _Grip.values) {
      final r = g == held ? 15.0 : 11.0;
      canvas.drawCircle(at(g), r + 2.5, Paint()..color = Colors.white);
      canvas.drawCircle(at(g), max(4, r), Paint()..color = g == _Grip.top || g == _Grip.chin ? const Color(0xFFE09B00) : Shop.red);
    }
  }

  @override
  bool shouldRepaint(_Lines old) => true;
}
