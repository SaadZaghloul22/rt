import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// One look for a name sticker. Everything is drawn on a 512 x 512 canvas.
class Design {
  final String id;
  final List<String> emojis;
  final List<String> Function(String name) words;
  final void Function(_Brush b, List<String> words) draw;
  const Design(this.id, this.emojis, this.words, this.draw);

  void paint(Canvas canvas, Size size, String name) {
    canvas.save();
    canvas.scale(size.width / 512, size.height / 512);
    draw(_Brush(canvas), words(name));
    canvas.restore();
  }

  Future<Uint8List> png(String name) async {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder), const Size(512, 512), name);
    final picture = recorder.endRecording();
    final image = await picture.toImage(512, 512);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    image.dispose();
    return data!.buffer.asUint8List();
  }
}

class _Brush {
  final Canvas c;
  _Brush(this.c);

  static const white = Color(0xFFFFFFFF);

  Paint fill(Color color) => Paint()..color = color;
  Paint line(Color color, double w) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// A filled shape with the white cut-out border stickers have.
  void shape(Path p, Color color, {Color? edge}) {
    c.drawPath(p, line(white, 34));
    c.drawPath(p, fill(color));
    if (edge != null) c.drawPath(p, line(edge, 8));
  }

  Path round(Rect r, double radius) => Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)));

  /// Heavy lettering as large as [box] allows, up to [top].
  void word(String text, Rect box, Color color, {double top = 170, Color? edge}) {
    TextPainter make(double size, Paint? stroke) => TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w800,
              fontSize: size,
              height: 1.3,
              color: stroke == null ? color : null,
              foreground: stroke,
            ),
          ),
          textDirection: TextDirection.rtl,
          maxLines: 1,
        )..layout();
    final probe = make(100, null);
    final size = [top, box.width * 100 / max(1, probe.width), box.height * 100 / probe.height * 1.18].reduce(min);
    probe.dispose();
    for (final stroke in [if (edge != null) line(edge, size * .26), null]) {
      final p = make(size, stroke);
      p.paint(c, box.center - Offset(p.width / 2, p.height / 2));
      p.dispose();
    }
  }
}

Path _star(Offset o, int points, double outer, double inner) {
  final p = Path();
  for (var i = 0; i < points * 2; i++) {
    final r = i.isEven ? outer : inner;
    final a = i * pi / points - pi / 2;
    final q = o + Offset(cos(a), sin(a)) * r;
    i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
  }
  return p..close();
}

Path _heart(Offset o, double k) => Path()
  ..moveTo(o.dx, o.dy + 190 * k)
  ..cubicTo(o.dx - 280 * k, o.dy + 10 * k, o.dx - 220 * k, o.dy - 210 * k, o.dx - 90 * k, o.dy - 190 * k)
  ..cubicTo(o.dx - 40 * k, o.dy - 184 * k, o.dx - 10 * k, o.dy - 150 * k, o.dx, o.dy - 118 * k)
  ..cubicTo(o.dx + 10 * k, o.dy - 150 * k, o.dx + 40 * k, o.dy - 184 * k, o.dx + 90 * k, o.dy - 190 * k)
  ..cubicTo(o.dx + 220 * k, o.dy - 210 * k, o.dx + 280 * k, o.dy + 10 * k, o.dx, o.dy + 190 * k)
  ..close();

const _ink = Color(0xFF22262C);

final List<Design> designs = [
  Design('star', const ['⭐', '😎'], (n) => [n], (b, w) {
    b.shape(_star(const Offset(256, 256), 18, 234, 200), const Color(0xFFFFC93C));
    b.c.drawCircle(const Offset(256, 256), 178, b.line(const Color(0xFFE0751A), 8));
    b.word(w[0], const Rect.fromLTRB(96, 160, 416, 352), const Color(0xFFB3261E));
  }),
  Design('me', const ['🙋', '😊'], (n) => ['أنا', n], (b, w) {
    final p = b.round(const Rect.fromLTRB(26, 86, 486, 372), 74)
      ..addPath(
          Path()
            ..moveTo(116, 350)
            ..lineTo(96, 452)
            ..lineTo(212, 360)
            ..close(),
          Offset.zero);
    b.shape(p, const Color(0xFF14967A));
    b.word(w[0], const Rect.fromLTRB(80, 100, 432, 196), const Color(0xFFFFE08A), top: 80);
    b.word(w[1], const Rect.fromLTRB(62, 184, 450, 356), _Brush.white);
  }),
  Design('welcome', const ['🎉', '👋'], (n) => ['نوّرتنا يا', n], (b, w) {
    final tails = Path()
      ..moveTo(20, 236)
      ..lineTo(110, 236)
      ..lineTo(110, 398)
      ..lineTo(20, 398)
      ..lineTo(62, 317)
      ..close()
      ..moveTo(492, 236)
      ..lineTo(402, 236)
      ..lineTo(402, 398)
      ..lineTo(492, 398)
      ..lineTo(450, 317)
      ..close();
    b.shape(tails, const Color(0xFFA81E4B));
    b.shape(b.round(const Rect.fromLTRB(68, 190, 444, 360), 16), const Color(0xFFE8396F));
    b.word(w[0], const Rect.fromLTRB(70, 82, 442, 184), const Color(0xFFA81E4B), top: 78, edge: _Brush.white);
    b.word(w[1], const Rect.fromLTRB(88, 198, 424, 352), _Brush.white);
  }),
  Design('morning', const ['☀️', '😊'], (n) => ['صباح الخير', n], (b, w) {
    for (var i = 0; i <= 12; i++) {
      final a = pi + i * pi / 12;
      final d = Offset(cos(a), sin(a));
      b.c.drawLine(const Offset(256, 252) + d * 150, const Offset(256, 252) + d * 205, b.line(_Brush.white, 44));
      b.c.drawLine(const Offset(256, 252) + d * 150, const Offset(256, 252) + d * 205, b.line(const Color(0xFFF08A2C), 18));
    }
    b.shape(
        Path()
          ..moveTo(126, 256)
          ..arcTo(const Rect.fromLTRB(126, 126, 386, 386), pi, pi, false)
          ..close(),
        const Color(0xFFFFC93C));
    b.shape(b.round(const Rect.fromLTRB(30, 248, 482, 474), 46), const Color(0xFFFFF3D6), edge: const Color(0xFFF08A2C));
    b.word(w[0], const Rect.fromLTRB(70, 256, 442, 338), const Color(0xFFC25A00), top: 66);
    b.word(w[1], const Rect.fromLTRB(58, 326, 454, 466), const Color(0xFF7A3300));
  }),
  Design('night', const ['🌙', '😴'], (n) => ['ليلة سعيدة', n], (b, w) {
    b.shape(b.round(const Rect.fromLTRB(36, 42, 476, 470), 90), const Color(0xFF27306E));
    b.c.drawPath(
        Path.combine(PathOperation.difference, Path()..addOval(const Rect.fromLTRB(196, 72, 316, 192)), Path()..addOval(const Rect.fromLTRB(226, 58, 346, 178))),
        b.fill(const Color(0xFFFFD98A)));
    for (final (x, y, r) in [(110.0, 120.0, 13.0), (398.0, 104.0, 16.0), (150.0, 186.0, 8.0), (366.0, 182.0, 9.0), (92.0, 402.0, 10.0), (424.0, 392.0, 12.0)]) {
      b.c.drawPath(_star(Offset(x, y), 4, r, r * .35), b.fill(_Brush.white));
    }
    b.word(w[0], const Rect.fromLTRB(80, 200, 432, 288), const Color(0xFFB9C4FF), top: 66);
    b.word(w[1], const Rect.fromLTRB(66, 280, 446, 442), _Brush.white);
  }),
  Design('congrats', const ['🎉', '👏'], (n) => ['مبروك يا', n], (b, w) {
    b.shape(b.round(const Rect.fromLTRB(30, 96, 482, 420), 60), const Color(0xFFFFFFFF), edge: const Color(0xFF6B3FA0));
    final r = Random(5);
    const colors = [Color(0xFFE8396F), Color(0xFFFFC93C), Color(0xFF14967A), Color(0xFF2F6BD8), Color(0xFF6B3FA0)];
    for (var i = 0; i < 46; i++) {
      final x = 56 + r.nextDouble() * 400;
      final y = 116 + r.nextDouble() * 284;
      if (y > 172 && y < 372 && x > 84 && x < 428) continue;
      b.c.save();
      b.c.translate(x, y);
      b.c.rotate(r.nextDouble() * 3);
      b.c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-10, -5, 10, 5), const Radius.circular(3)), b.fill(colors[i % 5]));
      b.c.restore();
    }
    b.word(w[0], const Rect.fromLTRB(90, 138, 422, 236), const Color(0xFFE8396F), top: 76);
    b.word(w[1], const Rect.fromLTRB(76, 222, 436, 382), const Color(0xFF4A2878));
  }),
  Design('food', const ['🍽️', '😋'], (n) => ['وقت الأكل', 'يا $n'], (b, w) {
    b.shape(Path()..addOval(const Rect.fromLTRB(28, 28, 484, 484)), const Color(0xFFFFFFFF), edge: const Color(0xFF2F7FA8));
    b.c.drawCircle(const Offset(256, 256), 188, b.line(const Color(0xFFD7E6EE), 10));
    b.word(w[0], const Rect.fromLTRB(110, 128, 402, 230), const Color(0xFF2F7FA8), top: 76);
    b.word(w[1], const Rect.fromLTRB(84, 224, 428, 362), const Color(0xFFD1531F));
  }),
  Design('road', const ['🚗', '💨'], (n) => [n, 'في السكة'], (b, w) {
    b.c.drawRect(const Rect.fromLTRB(238, 372, 274, 492), b.fill(_Brush.white));
    b.c.drawRect(const Rect.fromLTRB(246, 372, 266, 492), b.fill(const Color(0xFF8D949C)));
    b.shape(b.round(const Rect.fromLTRB(28, 78, 484, 388), 38), const Color(0xFF1E5FB4));
    b.c.drawPath(b.round(const Rect.fromLTRB(44, 94, 468, 372), 26), b.line(_Brush.white, 7));
    b.word(w[0], const Rect.fromLTRB(70, 104, 442, 262), _Brush.white);
    b.word(w[1], const Rect.fromLTRB(76, 258, 436, 360), const Color(0xFFFFD23F), top: 84);
  }),
  Design('leave', const ['🏖️', '😎'], (n) => [n, 'في إجازة'], (b, w) {
    final p = Path.combine(
      PathOperation.difference,
      b.round(const Rect.fromLTRB(24, 118, 488, 394), 26),
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(24, 256), radius: 34))
        ..addOval(Rect.fromCircle(center: const Offset(488, 256), radius: 34)),
    );
    b.shape(p, const Color(0xFFFF8A3D));
    for (double y = 138; y < 380; y += 26) {
      b.c.drawLine(Offset(96, y), Offset(96, y + 12), b.line(_Brush.white, 6));
    }
    b.word(w[0], const Rect.fromLTRB(116, 126, 444, 276), _Brush.white);
    b.word(w[1], const Rect.fromLTRB(116, 272, 440, 380), const Color(0xFF5A2300), top: 84);
  }),
  Design('online', const ['🟢', '💬'], (n) => [n, 'أونلاين'], (b, w) {
    b.shape(b.round(const Rect.fromLTRB(22, 130, 490, 382), 120), _ink);
    b.word(w[0], const Rect.fromLTRB(88, 140, 424, 284), _Brush.white);
    b.word(w[1], const Rect.fromLTRB(140, 276, 330, 364), const Color(0xFF7BE39A), top: 66);
    b.c.drawCircle(const Offset(368, 322), 17, b.fill(const Color(0xFF35D06A)));
  }),
  Design('away', const ['🚪', '🙈'], (n) => [n, 'مش هنا دلوقتي'], (b, w) {
    b.c.drawPath(
        Path()
          ..moveTo(130, 190)
          ..lineTo(256, 60)
          ..lineTo(382, 190),
        b.line(_Brush.white, 34));
    b.c.drawPath(
        Path()
          ..moveTo(130, 190)
          ..lineTo(256, 60)
          ..lineTo(382, 190),
        b.line(const Color(0xFF8D949C), 9));
    b.c.drawCircle(const Offset(256, 58), 15, b.fill(const Color(0xFF8D949C)));
    b.shape(b.round(const Rect.fromLTRB(26, 180, 486, 454), 34), const Color(0xFFC6393F));
    b.word(w[0], const Rect.fromLTRB(60, 188, 452, 346), _Brush.white);
    b.word(w[1], const Rect.fromLTRB(58, 344, 454, 440), const Color(0xFFFFE2A8), top: 70);
  }),
  Design('heart', const ['❤️', '🥰'], (n) => ['مع تحيات', n], (b, w) {
    b.shape(_heart(const Offset(256, 262), 1.12), const Color(0xFFE8374A));
    b.word(w[0], const Rect.fromLTRB(112, 118, 400, 206), const Color(0xFFFFD6DB), top: 62);
    b.word(w[1], const Rect.fromLTRB(82, 194, 430, 334), _Brush.white);
  }),
];
