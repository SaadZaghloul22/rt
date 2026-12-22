import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/shelf.dart';
import '../game/warp.dart';
import '../kit/kit.dart';
import '../kit/sound.dart';
import '../widgets/cloth.dart';
import '../widgets/squishy_painter.dart';

Future<void> showBox(BuildContext context, Piece piece) => showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xE63A1D12),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, _, _) => _Box(piece: piece),
      transitionBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    );

class _Box extends StatefulWidget {
  final Piece piece;
  const _Box({required this.piece});

  @override
  State<_Box> createState() => _BoxState();
}

class _BoxState extends State<_Box> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  final _card = GlobalKey();
  bool _sung = false;

  @override
  void initState() {
    super.initState();
    _a
      ..addListener(() {
        if (_sung || _a.value < .5) return;
        _sung = true;
        HapticFeedback.mediumImpact();
        Sfx.play('win');
      })
      ..forward();
    Sfx.play('pop');
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _a,
            builder: (context, _) {
              final open = _a.value >= .5;
              final grow = Curves.elasticOut.transform(((_a.value - .5) / .5).clamp(0, 1));
              return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(
                  child: RepaintBoundary(
                    key: _card,
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 26),
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                      decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(30)),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(open ? 'طلعلك' : 'بتتفتح...', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink)),
                        Flexible(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: open
                                ? Transform.scale(scale: max(.05, grow), child: CustomPaint(painter: SquishyPainter(widget.piece, Warp())))
                                : Transform.rotate(angle: sin(_a.value * 62) * .09, child: const CustomPaint(painter: _Carton())),
                          ),
                        ),
                        Text(open ? widget.piece.name : '',
                            key: const Key('won'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 30, height: 1.3, fontWeight: FontWeight.w800, color: ink)),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Opacity(
                  opacity: open ? 1 : 0,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    FilledButton(
                      key: const Key('squeeze-it'),
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFFB23E), foregroundColor: ink),
                      onPressed: open ? () => Navigator.of(context).pop() : null,
                      child: const Text('اعصرها'),
                    ),
                    const SizedBox(width: 12),
                    TextButton.icon(
                      key: const Key('share'),
                      onPressed: open
                          ? () => shareCard(_card, 'طلعلي ${widget.piece.name} في سكوشي أكلات!\n${Kit.of(context).storeUrl}', file: 'squishy.png')
                          : null,
                      icon: const Icon(Icons.share_rounded, color: Colors.white),
                      label: const Text('ابعتها', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                  ]),
                ),
              ]);
            },
          ),
        ),
      );
}

/// A plain sweets box tied with string.
class _Carton extends CustomPainter {
  const _Carton();

  @override
  void paint(Canvas canvas, Size s) {
    final u = s.width;
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(u * .2, u * .38, u * .6, u * .42), Radius.circular(u * .03));
    canvas.drawRRect(body, Paint()..color = const Color(0xFFC4472A));
    final lid = RRect.fromRectAndRadius(Rect.fromLTWH(u * .16, u * .27, u * .68, u * .14), Radius.circular(u * .03));
    canvas.drawRRect(lid, Paint()..color = const Color(0xFFDE6240));
    final string = Paint()
      ..color = const Color(0xFFFFD9A0)
      ..strokeWidth = u * .035
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(u * .5, u * .27), Offset(u * .5, u * .8), string);
    final bow = Path()
      ..moveTo(u * .5, u * .27)
      ..cubicTo(u * .3, u * .1, u * .24, u * .28, u * .5, u * .27)
      ..cubicTo(u * .7, u * .1, u * .76, u * .28, u * .5, u * .27);
    canvas.drawPath(bow, string);
  }

  @override
  bool shouldRepaint(_Carton old) => false;
}
