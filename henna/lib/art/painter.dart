import 'dart:collection';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/look.dart';
import 'bodies.dart';
import 'henna.dart';
import 'pen.dart';

const box = Size(780, 1290);

final _pens = LinkedHashMap<String, Pen>();

/// The marks of a design; the latest ones are kept because lists ask for the same design again and again.
Pen penFor(Look look) {
  final key = look.drawing;
  final pen = _pens.remove(key) ?? compose(look.style, look.body, look.seed, look.name.isNotEmpty);
  _pens[key] = pen;
  if (_pens.length > 60) _pens.remove(_pens.keys.first);
  return pen;
}

final _outlines = <String, Path?>{};

Path? outlineOf(String id) => _outlines.putIfAbsent(id, () {
      final pts = bodies[id]!.outline;
      if (pts.isEmpty) return null;
      final path = Path()..moveTo(pts[0], pts[1]);
      for (var i = 2; i < pts.length; i += 2) {
        path.lineTo(pts[i], pts[i + 1]);
      }
      return path..close();
    });

enum Ground {
  /// On a hand, foot or arm.
  skin,

  /// Black on white, to trace on paper.
  paper,

  /// Nothing behind it, to lay over a photo.
  none,
}

/// Number of steps, with one more for the name.
int stepsOf(Pen pen, bool named) => pen.stages.length + (named ? 1 : 0);

void paintHenna(
  Canvas canvas,
  Size size,
  Pen pen,
  Look look, {
  double upTo = double.infinity,
  Ground ground = Ground.skin,
  double strength = 1,
  bool ghost = false,
}) {
  final scale = min(size.width / box.width, size.height / box.height);
  canvas.save();
  canvas.translate((size.width - box.width * scale) / 2, (size.height - box.height * scale) / 2);
  canvas.scale(scale);
  final outline = outlineOf(look.body);
  final skin = skins[look.skin];
  final ink = ground == Ground.paper ? const Color(0xFF1B1B1B) : inks[look.ink];

  if (ground == Ground.skin) {
    if (outline != null) {
      canvas.drawPath(outline.shift(const Offset(0, 10)), Paint()..color = const Color(0x22000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
      canvas.clipRect(const Rect.fromLTRB(-60, -30, 840, 1290));
      canvas.drawPath(
        outline,
        Paint()
          ..shader = ui.Gradient.linear(const Offset(120, 100), const Offset(640, 1250), [Color.lerp(skin, Colors.white, .16)!, Color.lerp(skin, const Color(0xFF7A3E1E), .1)!]),
      );
      _nails(canvas, look.body, skin);
    }
  } else if (ground == Ground.paper && outline != null) {
    canvas.drawPath(outline, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.4..color = const Color(0xFFB9B4AC));
  }

  // The henna sits in its own layer, so gaps can cut through to the skin or the photo.
  final light = ink.computeLuminance() > .6;
  canvas.saveLayer(
    const Rect.fromLTRB(-60, -30, 840, 1310),
    Paint()
      ..color = Colors.white.withValues(alpha: strength)
      ..blendMode = ground == Ground.none && !light ? BlendMode.multiply : BlendMode.srcOver,
  );
  if (outline != null && ground != Ground.none) canvas.clipPath(outline);
  final fill = Paint()..color = ink;
  final line = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  void draw(Mark m, [Color? as]) {
    if (m.width == 0) {
      canvas.drawPath(m.path, fill..blendMode = m.gap ? BlendMode.clear : BlendMode.srcOver..color = as ?? ink);
    } else {
      canvas.drawPath(m.path, line..strokeWidth = m.width..blendMode = m.gap ? BlendMode.clear : BlendMode.srcOver..color = as ?? ink);
    }
  }

  final whole = min(upTo, pen.stages.length.toDouble()).floor();
  for (var i = 0; i < whole; i++) {
    pen.stages[i].marks.forEach(draw);
  }
  if (whole < pen.stages.length) {
    final marks = pen.stages[whole].marks;
    if (ghost) {
      for (final m in marks) {
        if (!m.gap) draw(m, ink.withValues(alpha: .16));
      }
    }
    final at = (upTo - whole) * marks.length;
    for (var i = 0; i < marks.length && i < at; i++) {
      final part = (at - i).clamp(0.0, 1.0);
      final m = marks[i];
      if (part >= 1 || m.gap) {
        draw(m);
      } else {
        // The line grows from its start; solid shapes are outlined first.
        for (final metric in m.path.computeMetrics()) {
          canvas.drawPath(metric.extractPath(0, metric.length * part), line..strokeWidth = m.width == 0 ? 2.4 : m.width..blendMode = BlendMode.srcOver..color = ink);
        }
      }
    }
  }
  if (look.name.isNotEmpty && pen.nameBox.length == 4 && upTo > pen.stages.length) {
    _name(canvas, look.name, pen.nameBox, ink, (upTo - pen.stages.length).clamp(0.0, 1.0));
  }
  canvas.restore();
  canvas.restore();
}

void _nails(Canvas canvas, String body, Color skin) {
  if (body != 'hand' && body != 'foot') return;
  final fill = Paint()..color = Color.lerp(skin, const Color(0xFFFFE9E0), .55)!;
  for (final l in bodies[body]!.limbs) {
    final dx = l.tx - l.x, dy = l.ty - l.y;
    canvas.save();
    canvas.translate(l.tx, l.ty);
    canvas.rotate(atan2(dx, -dy));
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, -l.tip * .16), width: l.tip * 1.1, height: l.tip * 1.36), Radius.circular(l.tip * .52)), fill);
    canvas.restore();
  }
}

void _name(Canvas canvas, String name, List<double> spot, Color ink, double shown) {
  TextPainter lay(double size) => TextPainter(
        text: TextSpan(text: name, style: TextStyle(fontFamily: 'Ruqaa', fontFamilyFallback: const ['ShotDevanagari', 'ShotBengali'], fontWeight: FontWeight.w700, fontSize: size, color: ink.withValues(alpha: shown))),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
  var size = spot[3] * .92;
  var text = lay(size);
  if (text.width > spot[2]) {
    size *= spot[2] / text.width;
    text.dispose();
    text = lay(size);
  }
  final base = text.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  text.paint(canvas, Offset(spot[0] - text.width / 2, spot[1] + size * .27 - base));
  text.dispose();
}

class HennaPainter extends CustomPainter {
  final Look look;
  final double upTo;
  final Ground ground;
  final double strength;
  final bool ghost;
  HennaPainter(this.look, {this.upTo = double.infinity, this.ground = Ground.skin, this.strength = 1, this.ghost = false});

  @override
  void paint(Canvas canvas, Size size) => paintHenna(canvas, size, penFor(look), look, upTo: upTo, ground: ground, strength: strength, ghost: ghost);

  @override
  bool shouldRepaint(HennaPainter old) => old.look != look || old.upTo != upTo || old.ground != ground || old.strength != strength || old.ghost != ghost;
}

/// A picture to share: the design on a page with the app's name under it.
Future<Uint8List> renderPicture(Look look, String footer, {Ground ground = Ground.skin}) async {
  const width = 1400.0, height = 2360.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(const Rect.fromLTWH(0, 0, width, height), Paint()..color = ground == Ground.paper ? Colors.white : const Color(0xFFF7EFE2));
  canvas.save();
  canvas.translate(20, 0);
  paintHenna(canvas, const Size(width - 40, height - 110), penFor(look), look, ground: ground);
  canvas.restore();
  if (ground != Ground.paper) canvas.drawRect(const Rect.fromLTWH(0, height - 110, width, 110), Paint()..color = const Color(0xFF6E2418));
  final text = TextPainter(
    text: TextSpan(text: footer, style: TextStyle(fontFamily: 'Cairo', fontFamilyFallback: const ['ShotDevanagari', 'ShotBengali'], fontWeight: FontWeight.w800, fontSize: 46, color: ground == Ground.paper ? const Color(0xFF777777) : const Color(0xFFF3D9A6))),
    textDirection: TextDirection.ltr,
  )..layout();
  text.paint(canvas, Offset((width - text.width) / 2, height - 55 - text.height / 2));
  text.dispose();
  final image = await recorder.endRecording().toImage(width.toInt(), height.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// A design drawn once into a picture, so long lists scroll smoothly.
class DesignThumb extends StatefulWidget {
  final Look look;
  const DesignThumb(this.look, {super.key});

  @override
  State<DesignThumb> createState() => _DesignThumbState();
}

class _DesignThumbState extends State<DesignThumb> {
  static final _cache = LinkedHashMap<Look, ui.Image>();
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(DesignThumb old) {
    super.didUpdateWidget(old);
    if (old.look != widget.look) _load();
  }

  Future<void> _load() async {
    final look = widget.look;
    final known = _cache.remove(look);
    if (known != null) {
      _cache[look] = known;
      _show(known.clone());
      return;
    }
    const width = 390, height = 645;
    final recorder = ui.PictureRecorder();
    paintHenna(Canvas(recorder), Size(width.toDouble(), height.toDouble()), penFor(look), look);
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    _cache[look] = image;
    if (_cache.length > 40) _cache.remove(_cache.keys.first)?.dispose();
    if (mounted && widget.look == look) _show(image.clone());
  }

  void _show(ui.Image image) {
    _image?.dispose();
    _image = image;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: box.width / box.height,
        child: _image == null ? const SizedBox.expand() : RawImage(image: _image, fit: BoxFit.contain),
      );
}
