import 'dart:async';

import 'package:flutter/material.dart';

import '../art/henna.dart';
import '../art/painter.dart';
import '../art/pen.dart';
import '../data/look.dart';
import '../data/words.dart';
import 'home_screen.dart';

/// Draws a lesson: marks on plain paper, no hand.
class LessonPainter extends CustomPainter {
  final Pen pen;
  final double upTo;
  final bool ghost;
  LessonPainter(this.pen, {this.upTo = double.infinity, this.ghost = false});

  /// The big square in the middle of the page where every lesson fits.
  static const _window = Rect.fromLTWH(30, 285, 720, 720);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.shortestSide / _window.width;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(k);
    canvas.translate(-_window.center.dx, -_window.center.dy);
    paintHenna(canvas, box, pen, const Look(style: 'simple', body: 'motif', seed: 0, skin: 0), upTo: upTo, ground: Ground.none, ghost: ghost);
    canvas.restore();
  }

  @override
  bool shouldRepaint(LessonPainter old) => old.upTo != upTo || old.pen != pen || old.ghost != ghost;
}

/// Shows how a design grows, one part at a time.
class StepsScreen extends StatefulWidget {
  final Look? look;
  final String? id;
  const StepsScreen({super.key, required Look this.look}) : id = null;
  const StepsScreen.lesson(String this.id, {super.key}) : look = null;

  @override
  State<StepsScreen> createState() => _StepsScreenState();
}

class _StepsScreenState extends State<StepsScreen> with SingleTickerProviderStateMixin {
  late final Pen _pen = widget.look == null ? lesson(widget.id!) : penFor(widget.look!);
  late final bool _named = widget.look?.name.isNotEmpty ?? false;
  late final int _count = stepsOf(_pen, _named);
  late final _time = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  /// The part being drawn now; [_time] is how much of it is on the page.
  int _at = 0;
  bool _playing = true;

  /// The short pause between two parts.
  Timer? _rest;

  @override
  void initState() {
    super.initState();
    _time.addStatusListener((s) {
      if (s != AnimationStatus.completed) return;
      if (_playing && _at < _count - 1) {
        _rest = Timer(const Duration(milliseconds: 500), () {
          if (mounted && _playing && _time.isCompleted) _go(_at + 1);
        });
      } else {
        setState(() => _playing = false);
      }
    });
    _go(0);
  }

  @override
  void dispose() {
    _rest?.cancel();
    _time.dispose();
    super.dispose();
  }

  void _go(int step) {
    setState(() => _at = step.clamp(0, _count - 1));
    _time.duration = Duration(milliseconds: (1200 + 26 * (_at < _pen.stages.length ? _pen.stages[_at].marks.length : 1)).clamp(1200, 4200));
    _time.forward(from: 0);
  }

  void _toggle() {
    if (!_playing && _time.isCompleted && _at == _count - 1) {
      _playing = true;
      _go(0);
      return;
    }
    setState(() => _playing = !_playing);
    if (_playing) {
      _time.isCompleted ? _go(_at + 1) : _time.forward();
    } else {
      _time.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = _at < _pen.stages.length ? _pen.stages[_at].key : 'name';
    final finished = !_playing && _at == _count - 1 && _time.isCompleted;
    final look = widget.look;
    // The arrows point the way the page reads.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Scaffold(
      backgroundColor: look?.body == 'motif' ? skins[look!.skin] : Pal.cream,
      appBar: AppBar(
        backgroundColor: Pal.wine,
        foregroundColor: Pal.pale,
        titleTextStyle: const TextStyle(fontFamily: 'Cairo', fontFamilyFallback: ['ShotDevanagari', 'ShotBengali'], fontSize: 19, fontWeight: FontWeight.w800, color: Pal.pale),
        title: Text(look == null ? context.t('l_${widget.id}') : context.t('steps')),
      ),
      body: Column(children: [
        Expanded(
          child: InteractiveViewer(
            maxScale: 5,
            child: SizedBox.expand(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: AnimatedBuilder(
                  animation: _time,
                  builder: (_, _) => CustomPaint(
                    key: const Key('steps-canvas'),
                    painter: look == null ? LessonPainter(_pen, upTo: _at + _time.value, ghost: true) : HennaPainter(look, upTo: _at + _time.value, ghost: true),
                  ),
                ),
              ),
            ),
          ),
        ),
        Material(
          color: Colors.white,
          elevation: 10,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                for (var i = 0; i < _count; i++)
                  Expanded(
                    child: Container(
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(color: i <= _at ? Pal.wine : const Color(0xFFEADBC3), borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
              ]),
              const SizedBox(height: 10),
              Text(finished ? context.t('done') : context.tn('step', _at + 1, _count), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: Color(0xFF97622B))),
              Text(context.t('s_$key'), key: const Key('stage'), style: const TextStyle(fontSize: 21, height: 1.45, fontWeight: FontWeight.w800)),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 50),
                child: Text(context.t('t_$key'), style: const TextStyle(fontSize: 15.5, height: 1.55)),
              ),
              const SizedBox(height: 8),
              Row(children: [
                IconButton.outlined(
                  key: const Key('prev'),
                  tooltip: context.t('back'),
                  onPressed: _at == 0
                      ? null
                      : () {
                          _playing = false;
                          _go(_at - 1);
                        },
                  icon: Icon(rtl ? Icons.skip_next_rounded : Icons.skip_previous_rounded),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('play'),
                    style: FilledButton.styleFrom(backgroundColor: Pal.wine, foregroundColor: Pal.pale),
                    onPressed: _toggle,
                    icon: Icon(finished ? Icons.replay_rounded : (_playing ? Icons.pause_rounded : Icons.play_arrow_rounded)),
                    label: Text(context.t(finished ? 'again' : (_playing ? 'pause' : 'play'))),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.outlined(
                  key: const Key('next'),
                  tooltip: context.t('next'),
                  onPressed: _at == _count - 1
                      ? null
                      : () {
                          _playing = false;
                          _go(_at + 1);
                        },
                  icon: Icon(rtl ? Icons.skip_previous_rounded : Icons.skip_next_rounded),
                ),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}
