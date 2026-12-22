import 'dart:math';

import 'package:flutter/material.dart';

import '../data/shapes.dart';

class Tint {
  static const skins = [Color(0xFFF6D3B4), Color(0xFFE3B088), Color(0xFFC68A5E), Color(0xFF8E5A38)];
  static const hairs = [Color(0xFF231815), Color(0xFF4A2C1B), Color(0xFF7B4A25), Color(0xFFB9843F), Color(0xFF8C8C90)];
  static const scarves = [Color(0xFF2E6E78), Color(0xFFB85C6E), Color(0xFFCFAE7E), Color(0xFF4B4F86), Color(0xFF2B2B30)];
}

/// How the drawn person looks, apart from the face shape.
@immutable
class Person {
  final bool woman;
  final int skin;
  final int hair;
  const Person({this.woman = false, this.skin = 1, this.hair = 0});

  @override
  bool operator ==(Object other) => other is Person && other.woman == woman && other.skin == skin && other.hair == hair;
  @override
  int get hashCode => Object.hash(woman, skin, hair);
}

/// A simple drawn head: any face shape with any hair, beard, scarf or glasses from the style list.
class Portrait extends CustomPainter {
  final FaceShape shape;
  final Person person;
  final String? hair;
  final String? beard;
  final String? scarf;
  final String? glasses;

  /// Only the face outline, for the shape picker.
  final bool plain;
  const Portrait(this.shape, this.person, {this.hair, this.beard, this.scarf, this.glasses, this.plain = false});

  @override
  void paint(Canvas canvas, Size size) => _Head(canvas, size, this).draw();

  @override
  bool shouldRepaint(Portrait old) =>
      old.shape != shape || old.person != person || old.hair != hair || old.beard != beard || old.scarf != scarf || old.glasses != glasses || old.plain != plain;
}

class _Head {
  final Canvas c;
  final Size size;
  final Portrait p;
  late final double u = min(size.width / 2.55, size.height / 3.15);
  late final Offset o = Offset(size.width / 2, size.height / 2 - .06 * u);
  late final f = p.shape.frame;
  late final Color skin = Tint.skins[p.person.skin];
  late final Color skinDark = Color.lerp(skin, const Color(0xFF6B2E12), .28)!;
  late final Color hairColor = Tint.hairs[p.person.hair];
  late final Color hairLight = Color.lerp(hairColor, Colors.white, .16)!;

  /// Hair is designed on an average head and stretched to this one.
  late final double sx = max(f.brow, f.cheek) / .70;
  late final double sy = f.length;

  _Head(this.c, this.size, this.p);

  Offset at(num x, num y) => o + Offset(x.toDouble(), y.toDouble()) * u;
  Offset on(num x, num y) => at(x * sx, y * sy);

  Path smooth(List<Offset> w) {
    final path = Path();
    Offset mid(int i) => (w[i % w.length] + w[(i + 1) % w.length]) / 2;
    path.moveTo(mid(0).dx, mid(0).dy);
    for (var i = 1; i <= w.length; i++) {
      final k = w[i % w.length];
      final m = mid(i);
      path.quadraticBezierTo(k.dx, k.dy, m.dx, m.dy);
    }
    return path..close();
  }

  /// Points given for the right half only, from top to bottom; the left half mirrors them.
  List<Offset> both(List<(double, double)> right, Offset Function(num, num) map) => [
        for (final (x, y) in right) map(x, y),
        for (final (x, y) in right.reversed) map(-x, y),
      ];

  Paint fill(Color color) => Paint()..color = color;
  Paint line(Color color, double w) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = w * u
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void strand(List<Offset> pts, Color color, [double w = .02]) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length - 1; i++) {
      final m = (pts[i] + pts[i + 1]) / 2;
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, m.dx, m.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    c.drawPath(path, line(color, w));
  }

  late final Path face = smooth(both([
    (.02, -1.02 * f.length),
    (.34, -1.0 * f.length),
    (f.brow * .92, -.78 * f.length),
    (f.brow * 1.06, -.42 * f.length),
    (f.cheek * 1.05, -.12 * f.length),
    (f.cheek * 1.02, .18 * f.length),
    (f.jaw * 1.08, .52 * f.length),
    ((f.jaw + f.chin) * .56, .82 * f.length),
    (f.chin, 1.01 * f.length),
    (.02, 1.04 * f.length),
  ], at));

  void draw() {
    if (p.plain) {
      c.drawPath(face, fill(skin));
      c.drawPath(face, line(skinDark, .05));
      features();
      return;
    }
    if (p.scarf == null) hairBack();
    body();
    if (p.scarf != 'classic' && p.scarf != 'volume' && p.scarf != 'loose' && p.scarf != 'side') ears();
    c.drawPath(face, fill(skin));
    c.save();
    c.clipPath(face);
    // A soft shade on one side gives the face some depth.
    c.drawPath(face.shift(Offset(-.12 * u, -.03 * u)), Paint()..color = Colors.white.withValues(alpha: .13));
    c.restore();
    if (p.beard != null) beard();
    features();
    if (p.scarf != null) {
      scarf();
    } else {
      hairFront();
    }
    if (p.glasses != null) glasses();
  }

  void ears() {
    for (final s in [-1, 1]) {
      c.drawOval(Rect.fromCenter(center: at(s * f.cheek * 1.0, .02), width: .22 * u, height: .36 * u), fill(skinDark));
      c.drawOval(Rect.fromCenter(center: at(s * f.cheek * .99, .02), width: .17 * u, height: .30 * u), fill(skin));
    }
  }

  void body() {
    final w = p.person.woman ? .25 : .34;
    c.drawPath(smooth([at(-w, .5), at(w, .5), at(w, 1.15), at(w + .1, 1.5), at(-w - .1, 1.5), at(-w, 1.15)]), fill(skinDark));
    final shirt = p.person.woman ? const Color(0xFFF1ECE4) : const Color(0xFF33475F);
    c.drawPath(
      Path()
        ..moveTo(at(-1.25, 1.75).dx, at(-1.25, 1.75).dy)
        ..quadraticBezierTo(at(-1.15, 1.32).dx, at(-1.15, 1.32).dy, at(-w - .08, 1.22).dx, at(-w - .08, 1.22).dy)
        ..quadraticBezierTo(at(0, 1.55).dx, at(0, 1.55).dy, at(w + .08, 1.22).dx, at(w + .08, 1.22).dy)
        ..quadraticBezierTo(at(1.15, 1.32).dx, at(1.15, 1.32).dy, at(1.25, 1.75).dx, at(1.25, 1.75).dy)
        ..close(),
      fill(shirt),
    );
  }

  void features() {
    const ink = Color(0xFF2B1B14);
    final woman = p.person.woman;
    final browColor = p.plain ? ink : Color.lerp(hairColor, ink, .35)!;
    for (final s in [-1.0, 1.0]) {
      strand([at(s * .13, -.2), at(s * .27, woman ? -.29 : -.26), at(s * .42, -.19)], browColor, woman ? .035 : .055);
      final eye = at(s * .27, -.03);
      c.drawOval(Rect.fromCenter(center: eye, width: .2 * u, height: .115 * u), fill(Colors.white));
      c.drawCircle(eye, .052 * u, fill(const Color(0xFF3B2417)));
      c.drawCircle(eye - Offset(.016 * u, .018 * u), .014 * u, fill(Colors.white));
      strand([at(s * .16, -.02), at(s * .27, -.105), at(s * .385, -.03)], ink, woman ? .034 : .022);
      if (woman) strand([at(s * .375, -.04), at(s * .43, -.085)], ink, .026);
    }
    strand([at(.03, .02), at(.075, .22), at(.0, .27), at(-.05, .25)], skinDark, .026);
    final y = .5 * min(1.0, f.length);
    if (woman) {
      c.drawPath(smooth([at(-.19, y), at(-.08, y - .06), at(0, y - .03), at(.08, y - .06), at(.19, y), at(.07, y + .085), at(-.07, y + .085)]), fill(const Color(0xFFC4545C)));
      strand([at(-.16, y + .002), at(0, y + .018), at(.16, y + .002)], const Color(0xFF8E2F39), .016);
    } else {
      strand([at(-.17, y), at(0, y + .045), at(.17, y)], const Color(0xFF9A4B3C), .035);
    }
  }

  // ---------------------------------------------------------------- hair

  void piece(List<Offset> pts, [Color? color]) {
    final path = smooth(pts);
    c.drawPath(path, fill(color ?? hairColor));
  }

  /// Short sides that fade into the skin towards the ears.
  void sides(double alpha, {double low = -.02}) {
    for (final s in [-1.0, 1.0]) {
      final path = smooth([on(s * .56, -.9), on(s * .74, -.72), on(s * .755, -.35), on(s * .74, low), on(s * .67, low + .02), on(s * .655, -.3), on(s * .6, -.55)]);
      final box = path.getBounds();
      c.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [hairColor.withValues(alpha: alpha), hairColor.withValues(alpha: alpha * .15)]).createShader(box),
      );
    }
  }

  void curls(List<(double, double, double)> spots) {
    for (final (x, y, r) in spots) {
      c.drawCircle(on(x, y), r * u, fill(hairColor));
    }
    for (final (x, y, r) in spots) {
      c.drawArc(Rect.fromCircle(center: on(x, y), radius: r * u * .58), 3.6, 2.4, false, line(hairLight, .022));
    }
  }

  /// One side of long hair that falls in front of the shoulder.
  List<Offset> fall(double s, double bottom, {double wave = 0, double out = 0}) => [
        on(s * .0, -.93),
        on(s * .02, -1.13),
        on(s * .42, -1.13),
        on(s * .76, -.82),
        on(s * (.86 + out * .3), -.25),
        for (var i = 0; i <= 8; i++) at(s * sx * (.87 + out * i / 8 + wave * sin(i * 1.5)), -.02 + (bottom + .02) * i / 8),
        at(s * sx * (.6 + out * .4), bottom),
        for (var i = 7; i >= 1; i--) at(s * sx * (.68 + wave * .5 * sin(i * 1.5)), .0 + bottom * i / 8),
        on(s * .69, -.2),
        on(s * .58, -.52),
        on(s * .3, -.8),
      ];

  void hairBack() {
    void back(double bottom, double w, {double wave = 0}) => piece([
          for (var i = 0; i <= 8; i++) at(sx * (w + wave * sin(i * 1.5)), -.7 + (bottom + .7) * i / 8),
          at(0, bottom + .04),
          for (var i = 8; i >= 0; i--) at(-sx * (w + wave * sin(i * 1.5)), -.7 + (bottom + .7) * i / 8),
          on(-.45, -1.14),
          on(.45, -1.14),
        ], Color.lerp(hairColor, Colors.black, .22));
    switch (p.hair) {
      case 'straight' || 'fringe' || 'curtain':
        back(1.5, .84);
      case 'layers':
        back(1.52, .88);
      case 'waves':
        back(1.45, .9, wave: .05);
      case 'lob':
        back(1.12, .85);
      case 'bob':
        back(.72, .86);
      case 'flow':
        piece(both([(.3, -1.1), (.8, -.7), (.86, -.1), (.84, .5), (.6, .72)], on), Color.lerp(hairColor, Colors.black, .22));
      case 'bigcurls':
        for (final s in [-1.0, 1.0]) {
          curls([(s * .55, -.95, .3), (s * .84, -.6, .32), (s * .98, -.15, .33), (s * 1.0, .32, .33), (s * .9, .75, .32), (s * .66, 1.05, .28)]);
        }
        curls([(0, -1.05, .32)]);
    }
  }

  void hairFront() {
    final hl = hairLight;
    switch (p.hair) {
      case 'buzz':
        final cap = both([(.02, -1.07), (.4, -1.05), (.72, -.78), (.76, -.3), (.72, -.08), (.665, -.12), (.65, -.42), (.5, -.66), (.2, -.75), (.02, -.76)], on);
        piece(cap, hairColor.withValues(alpha: .78));
      case 'crop':
        sides(.75);
        piece([on(-.6, -.55), on(-.7, -.92), on(-.4, -1.17), on(0, -1.22), on(.4, -1.17), on(.7, -.92), on(.6, -.55), on(.42, -.44), on(.24, -.53), on(.08, -.43), on(-.1, -.53), on(-.26, -.43), on(-.44, -.52)]);
        for (final x in [-.38, -.18, .02, .22, .42]) {
          strand([on(x * .8, -1.05), on(x, -.8), on(x + .04, -.56)], hl);
        }
      case 'pomp':
        sides(.7);
        piece([on(-.56, -.6), on(-.68, -.92), on(-.62, -1.3), on(-.25, -1.55), on(.25, -1.58), on(.62, -1.36), on(.7, -.92), on(.56, -.6), on(.25, -.74), on(-.25, -.74)]);
        for (final x in [-.4, -.2, 0.0, .2, .4]) {
          strand([on(x * .95, -.76), on(x * 1.15, -1.1), on(x * 1.0, -1.42)], hl);
        }
      case 'quiff':
        sides(.8);
        piece([on(-.58, -.58), on(-.7, -.9), on(-.5, -1.14), on(-.1, -1.24), on(.25, -1.46), on(.62, -1.42), on(.78, -1.12), on(.6, -.86), on(.56, -.58), on(.3, -.76), on(-.2, -.68)]);
        for (final (x, e) in [(-.36, -.2), (-.12, .1), (.12, .4), (.34, .62)]) {
          strand([on(x, -.74), on(x + .06, -1.0), on(e, -1.26)], hl);
        }
      case 'fade':
        sides(.45, low: -.2);
        piece([on(-.56, -.58), on(-.7, -.9), on(-.56, -1.2), on(-.38, -1.12), on(-.2, -1.32), on(.0, -1.18), on(.2, -1.36), on(.38, -1.16), on(.6, -1.2), on(.7, -.88), on(.56, -.58), on(.3, -.7), on(.08, -.58), on(-.24, -.7)]);
        for (final (x, y) in [(-.35, -.92), (-.1, -.98), (.14, -1.0), (.38, -.94)]) {
          strand([on(x - .08, y + .2), on(x, y), on(x + .1, y - .14)], hl);
        }
      case 'sidepart':
        sides(.95);
        piece([on(-.6, -.42), on(-.75, -.75), on(-.6, -1.08), on(-.36, -1.12), on(-.32, -.8), on(-.5, -.6)]);
        piece([on(-.33, -.78), on(-.38, -1.13), on(.0, -1.3), on(.48, -1.22), on(.78, -.88), on(.74, -.36), on(.62, -.5), on(.34, -.7), on(.0, -.74)]);
        for (final y in [-1.12, -1.0, -.88]) {
          strand([on(-.26, y + .1), on(.15, y - .02), on(.58, y + .16)], hl);
        }
      case 'curly':
        sides(.7);
        curls([(-.52, -.78, .2), (-.6, -1.0, .2), (-.36, -1.12, .22), (-.1, -1.24, .23), (.18, -1.22, .23), (.44, -1.1, .22), (.6, -.96, .2), (.5, -.76, .19), (-.24, -.84, .2), (.04, -.88, .2), (.28, -.82, .19)]);
      case 'middle':
        sides(.8);
        for (final s in [-1.0, 1.0]) {
          piece([on(s * .01, -.9), on(s * .02, -1.2), on(s * .42, -1.24), on(s * .78, -.9), on(s * .82, -.38), on(s * .68, -.14), on(s * .6, -.38), on(s * .4, -.68)]);
          strand([on(s * .08, -1.04), on(s * .45, -.95), on(s * .69, -.45)], hl);
          strand([on(s * .1, -1.12), on(s * .56, -1.02), on(s * .76, -.5)], hl);
        }
      case 'flow':
        piece(both([(.02, -1.2), (.42, -1.18), (.8, -.8), (.85, -.2), (.8, .3), (.7, .2), (.68, -.2), (.58, -.55), (.3, -.76), (.02, -.8)], on));
        for (final s in [-1.0, 1.0]) {
          strand([on(s * .16, -.86), on(s * .56, -.8), on(s * .76, .1)], hl);
          strand([on(s * .1, -1.04), on(s * .66, -.92), on(s * .8, -.1)], hl);
        }
      case 'straight':
        for (final s in [-1.0, 1.0]) {
          piece(fall(s, 1.5));
          strand([on(s * .2, -1.0), on(s * .72, -.6), at(s * sx * .77, .3), at(s * sx * .76, 1.38)], hl);
        }
      case 'layers':
        for (final s in [-1.0, 1.0]) {
          piece(fall(s, 1.5, out: .06));
          for (final (y0, y1) in [(.35, .72), (.7, 1.05), (1.0, 1.4)]) {
            strand([at(s * sx * .74, y0), at(s * sx * .72, (y0 + y1) / 2), at(s * sx * .92, y1)], hl);
          }
          strand([on(s * .2, -1.0), on(s * .72, -.6), at(s * sx * .76, .3)], hl);
        }
      case 'waves':
        piece([on(-.34, -.86), on(-.36, -1.14), on(.1, -1.24), on(.6, -1.1), on(.86, -.6), for (var i = 0; i <= 8; i++) at(sx * (.88 + .07 * sin(i * 1.5)), -.1 + 1.55 * i / 8), at(.55 * sx, 1.42), for (var i = 7; i >= 1; i--) at(sx * (.68 + .05 * sin(i * 1.5)), 1.45 * i / 8), on(.68, -.22), on(.46, -.5), on(.0, -.76)]);
        piece([on(-.34, -.86), on(-.4, -1.14), on(-.76, -.84), on(-.88, -.2), for (var i = 0; i <= 8; i++) at(-sx * (.88 + .07 * sin(i * 1.5)), 1.45 * i / 8), at(-.55 * sx, 1.42), for (var i = 7; i >= 1; i--) at(-sx * (.7 + .05 * sin(i * 1.5)), 1.45 * i / 8), on(-.68, -.25), on(-.55, -.6)]);
        strand([on(-.2, -.98), on(.4, -.86), on(.76, -.3), at(sx * .82, .4), at(sx * .72, .8), at(sx * .84, 1.2)], hl);
        strand([on(-.44, -.98), on(-.72, -.5), at(-sx * .8, .3), at(-sx * .72, .7), at(-sx * .84, 1.2)], hl);
      case 'lob':
        for (final s in [-1.0, 1.0]) {
          piece(fall(s, 1.14, out: .02));
          strand([on(s * .2, -1.0), on(s * .72, -.6), at(s * sx * .77, .3), at(s * sx * .74, 1.02)], hl);
        }
      case 'bob':
        for (final s in [-1.0, 1.0]) {
          piece([on(s * .0, -.93), on(s * .02, -1.15), on(s * .44, -1.15), on(s * .8, -.82), on(s * .92, -.2), at(s * sx * .96, .3), at(s * sx * .84, .74), at(s * sx * .56, .72), at(s * sx * .66, .4), on(s * .69, -.2), on(s * .58, -.52), on(s * .3, -.8)]);
          strand([on(s * .2, -1.0), on(s * .74, -.6), at(s * sx * .83, .2), at(s * sx * .72, .62)], hl);
        }
      case 'curtain':
        for (final s in [-1.0, 1.0]) {
          piece(fall(s, 1.5));
          piece([on(s * .01, -.84), on(s * .01, -1.12), on(s * .5, -1.06), on(s * .8, -.6), on(s * .78, .1), on(s * .62, .2), on(s * .56, -.14), on(s * .4, -.46), on(s * .18, -.68)]);
          strand([on(s * .06, -.98), on(s * .42, -.76), on(s * .66, -.1)], hl);
          strand([on(s * .1, -1.04), on(s * .56, -.86), on(s * .73, -.2)], hl);
        }
      case 'fringe':
        for (final s in [-1.0, 1.0]) {
          piece(fall(s, 1.5));
        }
        piece([on(-.62, -.3), on(-.7, -.75), on(-.4, -1.12), on(0, -1.16), on(.4, -1.12), on(.7, -.75), on(.62, -.3), on(.4, -.27), on(.2, -.3), on(0, -.26), on(-.2, -.3), on(-.4, -.27)]);
        for (final x in [-.42, -.22, 0.0, .22, .42]) {
          strand([on(x * .5, -1.04), on(x * .95, -.7), on(x * 1.05, -.36)], hl);
        }
      case 'pixie':
        piece(both([(.02, -1.16), (.44, -1.14), (.78, -.8), (.82, -.25), (.74, .16), (.68, .02), (.68, -.32), (.56, -.58), (.02, -.8)], on));
        piece([on(-.48, -.72), on(-.4, -1.16), on(.1, -1.26), on(.6, -1.08), on(.8, -.6), on(.66, -.3), on(.44, -.36), on(.1, -.5), on(-.24, -.62)]);
        for (final y in [-1.06, -.92, -.78]) {
          strand([on(-.3, y + .1), on(.18, y), on(.6, y + .42)], hl);
        }
      case 'bigcurls':
        for (final s in [-1.0, 1.0]) {
          curls([(s * .2, -1.02, .25), (s * .48, -.92, .24), (s * .68, -.62, .22), (s * .78, -.22, .2), (s * .84, .2, .2)]);
        }
      case 'bun':
        curls([(0, -1.42, .3), (-.2, -1.32, .2), (.2, -1.32, .2)]);
        piece(both([(.02, -1.14), (.42, -1.11), (.76, -.78), (.79, -.25), (.7, -.12), (.68, -.38), (.52, -.64), (.02, -.8)], on));
        for (final s in [-1.0, 1.0]) {
          strand([on(s * .12, -.82), on(s * .1, -1.1)], hl);
          strand([on(s * .4, -.72), on(s * .26, -1.08)], hl);
          strand([on(s * .69, -.3), on(s * .79, .1), on(s * .7, .5)], hairColor, .05);
        }
    }
  }

  // ---------------------------------------------------------------- beard

  void beard() {
    final y = .5 * min(1.0, f.length);
    final area = Path()..addPolygon(both([(0, y - .15), (.2, y - .13), (.34, y - .06), (.5, y - .14), (f.cheek * .98, -.02), (f.cheek + .3, -.02), (f.cheek + .3, 2), (0, 2)], at), true);
    final all = Path.combine(PathOperation.intersect, face, area);
    final gap = smooth([at(-.2, y - .015), at(0, y - .05), at(.2, y - .015), at(.13, y + .1), at(-.13, y + .1)]);
    switch (p.beard) {
      case 'stubble':
        c.drawPath(all, fill(hairColor.withValues(alpha: .3)));
      case 'fullbeard':
        c.drawPath(Path.combine(PathOperation.difference, all, gap), fill(hairColor));
        c.drawPath(Path.combine(PathOperation.difference, all, gap), line(hairColor, .05));
      case 'longchin':
        c.drawPath(Path.combine(PathOperation.difference, all, gap), fill(hairColor.withValues(alpha: .85)));
        piece(both([(.0, .78 * f.length), (f.chin + .22, .76 * f.length), (f.chin + .2, 1.05 * f.length), (.14, 1.32 * f.length), (0, 1.36 * f.length)], at));
      case 'goatee':
        final ring = smooth([at(-.27, y - .13), at(0, y - .17), at(.27, y - .13), at(.3, y + .1), at(f.chin + .1, 1.02 * f.length), at(0, 1.1 * f.length), at(-f.chin - .1, 1.02 * f.length), at(-.3, y + .1)]);
        c.drawPath(Path.combine(PathOperation.difference, ring, gap), fill(hairColor));
    }
  }

  // ---------------------------------------------------------------- scarf

  void scarf() {
    final color = Tint.scarves[p.person.hair];
    final dark = Color.lerp(color, Colors.black, .28)!;
    final light = Color.lerp(color, Colors.white, .24)!;
    if (p.scarf == 'turban') {
      piece(both([(.02, -1.42), (.46, -1.38), (.86, -1.02), (.88, -.6), (.74, -.38), (.4, -.52), (.02, -.58)], on), color);
      for (final (a, b, d) in [(-.78, -.55, -.95), (-.7, -.85, -1.2), (-.5, -1.1, -1.36)]) {
        strand([on(a, b), on(0, d + .02), on(.8, b + .02)], dark, .025);
      }
      piece([on(-.18, -.68), on(-.12, -1.2), on(.14, -1.22), on(.2, -.68), on(.02, -.58)], light);
      strand([on(-.02, -.68), on(.0, -1.14)], dark, .02);
      return;
    }
    final tall = p.scarf == 'volume';
    final loose = p.scarf == 'loose';
    final outer = smooth(both([
      (.02, tall ? -1.5 : -1.2),
      (.5, tall ? -1.42 : -1.15),
      (.9, tall ? -.98 : -.8),
      (loose ? 1.04 : .92, -.1),
      (loose ? 1.0 : .84, .6),
      (.95, 1.12),
      (1.32, 1.45),
      (1.4, 1.8),
      (.02, 1.8),
    ], on));
    final hole = smooth(both([
      (.02, -.8 * f.length),
      (.34, -.78 * f.length),
      (f.brow * (loose ? .98 : .92), -.5 * f.length),
      (f.cheek * (loose ? .97 : .9), -.05 * f.length),
      (f.cheek * (loose ? .92 : .86), .3 * f.length),
      (f.jaw * .84, .66 * f.length),
      (f.chin * .9, .93 * f.length),
      (.02, .97 * f.length),
    ], at));
    final cloth = Path.combine(PathOperation.difference, outer, hole);
    c.drawPath(cloth, fill(color));
    c.save();
    c.clipPath(cloth);
    if (tall) {
      // The padded band under the scarf.
      c.drawPath(smooth(both([(.02, -1.0), (.5, -.94), (.76, -.62), (.7, -.36), (.56, -.6), (.02, -.76)], on)), fill(dark));
    }
    if (p.scarf == 'side') {
      piece([at(-1.3, 1.9), at(-1.0, 1.1), at(-.3, .95), at(.5, 1.0), at(1.05, .5), at(1.1, .95), at(.6, 1.45), at(-.4, 1.8)], light);
      strand([at(.95, .62), at(.4, 1.2), at(-.7, 1.45)], dark, .022);
      strand([at(1.0, .8), at(.5, 1.36), at(-.5, 1.66)], dark, .022);
    } else {
      piece([at(-.86, .55), at(-.4, 1.0), at(.1, 1.08), at(.62, .86), at(.9, .5), at(1.0, 1.0), at(.4, 1.5), at(-.5, 1.42)], light);
      strand([at(-.8, .75), at(-.1, 1.22), at(.8, .85)], dark, .022);
      strand([at(-.8, 1.0), at(.0, 1.42), at(.86, 1.05)], dark, .022);
    }
    for (final s in [-1.0, 1.0]) {
      strand([on(s * .2, tall ? -1.35 : -1.1), on(s * .74, -.7), on(s * .8, .2), on(s * .66, .8)], dark, .02);
      if (loose) strand([on(s * .3, -1.08), on(s * .9, -.6), on(s * .93, .3), on(s * .8, .9)], dark, .02);
    }
    c.restore();
    c.drawPath(hole, line(dark, .03));
  }

  // ---------------------------------------------------------------- glasses

  void glasses() {
    const frame = Color(0xFF1E1E24);
    final metal = p.glasses == 'aviator' ? const Color(0xFF8C7440) : frame;
    Path lens(double s) {
      final m = at(s * .285, -.02);
      Rect box(double w, double h) => Rect.fromCenter(center: m, width: w * u, height: h * u);
      Path rr(double w, double h, double r) => Path()..addRRect(RRect.fromRectAndRadius(box(w, h), Radius.circular(r * u)));
      return switch (p.glasses) {
        'roundg' => Path()..addOval(box(.42, .42)),
        'rect' => rr(.46, .25, .05),
        'squareg' => rr(.47, .38, .09),
        'aviator' => smooth([at(s * .08, -.18), at(s * .34, -.22), at(s * .53, -.14), at(s * .5, .12), at(s * .32, .25), at(s * .13, .12)]),
        'cateye' => smooth([at(s * .08, -.1), at(s * .3, -.18), at(s * .6, -.29), at(s * .53, .05), at(s * .32, .17), at(s * .11, .1)]),
        _ => smooth([at(s * .08, -.17), at(s * .3, -.19), at(s * .54, -.18), at(s * .5, .1), at(s * .3, .17), at(s * .12, .1)]),
      };
    }

    final thick = switch (p.glasses) { 'squareg' => .06, 'cateye' => .05, 'rect' => .035, _ => .024 };
    for (final s in [-1.0, 1.0]) {
      final l = lens(s);
      c.drawPath(l, fill(const Color(0x33BFE3F5)));
      c.drawPath(l, line(metal, thick));
      if (p.glasses == 'browline') strand([at(s * .06, -.15), at(s * .3, -.2), at(s * .57, -.17)], frame, .085);
      strand([at(s * .54, -.09), at(s * (f.cheek - .02), -.07)], metal, max(.028, thick * .7));
    }
    strand([at(-.08, -.06), at(0, -.1), at(.08, -.06)], metal, max(.026, thick * .7));
  }
}
