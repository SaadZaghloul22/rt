import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/beads.dart';
import '../data/pattern.dart';

const boardColor = Color(0xFFF4F6FA);
Color colorOf(Bead b) => Color(0xFF000000 | b.rgb);

/// Black or white, whichever reads better on a bead.
Color onBead(Bead b) => b.lab[0] > 62 ? const Color(0xFF1B1D22) : Colors.white;

/// Draws the beads; [cell] is the size of one peg. With [focus], the other colours fade.
void paintBeads(Canvas canvas, Pattern p, Brand brand, double cell, {int? focus, bool pegs = true, bool holes = true}) {
  final byColour = <int, List<double>>{};
  for (var y = 0; y < p.h; y++) {
    for (var x = 0; x < p.w; x++) {
      byColour.putIfAbsent(p.at(x, y), () => []).addAll([(x + .5) * cell, (y + .5) * cell]);
    }
  }
  final paint = Paint()..strokeCap = StrokeCap.round..isAntiAlias = true;
  final empty = byColour.remove(-1);
  if (empty != null && pegs) {
    canvas.drawRawPoints(ui.PointMode.points, Float32List.fromList(empty), paint..color = const Color(0xFFD3D9E4)..strokeWidth = cell * .26);
  }
  for (final e in byColour.entries) {
    final pts = Float32List.fromList(e.value);
    final color = colorOf(brand.beads[e.key]);
    final faded = focus != null && focus != e.key;
    canvas.drawRawPoints(ui.PointMode.points, pts, paint..color = faded ? Color.lerp(color, boardColor, .86)! : color..strokeWidth = cell * .97);
    if (holes) {
      canvas.drawRawPoints(ui.PointMode.points, pts, paint..color = faded ? const Color(0x14000000) : const Color(0x3D000000)..strokeWidth = cell * .34);
    }
  }
}

/// Lines between the boards.
void paintBoards(Canvas canvas, Pattern p, double cell) {
  final line = Paint()..color = const Color(0x8A5B6B8C)..strokeWidth = max(1, cell * .09);
  for (var x = peg; x < p.w; x += peg) {
    canvas.drawLine(Offset(x * cell, 0), Offset(x * cell, p.h * cell), line);
  }
  for (var y = peg; y < p.h; y += peg) {
    canvas.drawLine(Offset(0, y * cell), Offset(p.w * cell, y * cell), line);
  }
}

ui.Image beadImage(Pattern p, Brand brand, double cell, {int? focus, bool pegs = true}) {
  final recorder = ui.PictureRecorder();
  paintBeads(Canvas(recorder), p, brand, cell, focus: focus, pegs: pegs, holes: cell >= 6);
  final picture = recorder.endRecording();
  final image = picture.toImageSync((p.w * cell).ceil(), (p.h * cell).ceil());
  picture.dispose();
  return image;
}

/// A pattern as a small still picture.
class PatternView extends StatefulWidget {
  final Pattern pattern;
  final Brand brand;
  final bool pegs;
  const PatternView({super.key, required this.pattern, required this.brand, this.pegs = false});

  @override
  State<PatternView> createState() => _PatternViewState();
}

class _PatternViewState extends State<PatternView> {
  ui.Image? _image;
  int _print = 0;

  void _draw() {
    final p = widget.pattern;
    final print = Object.hash(p.w, p.h, p.brand, Object.hashAll(p.cells));
    if (_image != null && print == _print) return;
    _print = print;
    _image?.dispose();
    _image = beadImage(p, widget.brand, (420 / max(p.w, p.h)).clamp(4, 14).toDouble(), pegs: widget.pegs);
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _draw();
    return AspectRatio(aspectRatio: widget.pattern.w / widget.pattern.h, child: RawImage(image: _image, fit: BoxFit.contain, filterQuality: FilterQuality.medium));
  }
}

/// The colour numbers on the beads that are visible and large enough.
class CodesPainter extends CustomPainter {
  final Pattern pattern;
  final Brand brand;
  final TransformationController view;
  final int? focus;
  final int version;
  CodesPainter(this.pattern, this.brand, this.view, this.focus, this.version) : super(repaint: view);
  static final _texts = <String, TextPainter>{};

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / pattern.w;
    final zoom = view.value.getMaxScaleOnAxis();
    if (cell * zoom < 17) return;
    final a = view.toScene(Offset.zero), b = view.toScene(Offset(size.width, size.width * 2.4));
    final x0 = max(0, (a.dx / cell).floor()), x1 = min(pattern.w - 1, (b.dx / cell).ceil());
    final y0 = max(0, (a.dy / cell).floor()), y1 = min(pattern.h - 1, (b.dy / cell).ceil());
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final c = pattern.at(x, y);
        if (c < 0 || (focus != null && focus != c)) continue;
        final bead = brand.beads[c];
        final t = _texts.putIfAbsent(
          '${brand.id}$c',
          () => TextPainter(
            text: TextSpan(text: bead.short, style: TextStyle(fontFamily: 'Cairo', fontSize: 20, height: 1, fontWeight: FontWeight.w800, color: onBead(bead))),
            textDirection: TextDirection.ltr,
          )..layout(),
        );
        final k = min(cell * .84 / t.width, cell * .5 / t.height);
        canvas.save();
        canvas.translate((x + .5) * cell, (y + .5) * cell);
        canvas.scale(k);
        canvas.drawCircle(Offset.zero, t.width * .56, Paint()..color = colorOf(bead));
        t.paint(canvas, Offset(-t.width / 2, -t.height / 2));
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(CodesPainter old) => old.version != version || old.focus != focus || old.pattern != pattern || old.brand != brand;
}
