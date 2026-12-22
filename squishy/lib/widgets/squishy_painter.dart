import 'dart:math';

import 'package:flutter/material.dart';

import '../game/shelf.dart';
import '../game/snacks.dart';
import '../game/warp.dart';

/// Draws one snack through a [Warp]. The drawing is made of points only, so all of it bends.
class SquishyPainter extends CustomPainter {
  final Piece piece;
  final Warp warp;

  /// A plain silhouette, for snacks that are not in the collection yet.
  final bool hidden;
  SquishyPainter(this.piece, this.warp, {this.hidden = false, super.repaint});

  static double unit(Size s) => min(s.width / 2.75, s.height / 2.5);

  late Canvas _c;
  late double _u;
  late Offset _o;
  late Color _body;
  late Color _shade;
  late Color _trim;

  Offset _p(Offset p) => _o + warp.apply(p) * _u;

  @override
  void paint(Canvas canvas, Size size) {
    _c = canvas;
    _u = unit(size);
    _o = size.center(Offset.zero);
    final s = piece.snack;
    final look = looks[piece.look];
    _body = look.body ?? s.body;
    _shade = look.shade ?? s.shade;
    _trim = look.trim ?? s.trim;

    final press = min(1.0, warp.depth);
    final outline = _shape(s.outline);
    final low = s.outline.map((p) => p.dy).reduce(max);
    // The shadow grows as the snack flattens.
    _c.drawOval(
      Rect.fromCenter(center: _o + Offset(0, (low + .1) * _u), width: (1.75 + .2 * press) * _u, height: .26 * _u),
      Paint()
        ..color = const Color(0x2E5A2A12)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, .07 * _u),
    );
    if (hidden) {
      _c.drawPath(outline, Paint()..color = const Color(0xFFE2CDBB));
      return;
    }
    final box = outline.getBounds();
    if (s.detail == Detail.ring) {
      outline
        ..fillType = PathFillType.evenOdd
        ..addPath(_shape([for (var i = 0; i < 40; i++) Offset(cos(i * pi / 20), sin(i * pi / 20)) * .34]), Offset.zero);
    }
    _c.save();
    _c.clipPath(outline);
    _c.drawRect(
      box,
      Paint()..shader = RadialGradient(center: const Alignment(-.3, -.5), radius: 1.05, colors: [Color.lerp(_body, Colors.white, .28)!, _body, _shade], stops: const [0, .52, 1]).createShader(box),
    );
    _details(s);
    if (look.stars) _stars();
    _dents();
    _shine(s, press);
    _c.restore();
    _c.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .035 * _u
        ..strokeJoin = StrokeJoin.round
        ..color = Color.lerp(_shade, Colors.black, .12)!,
    );
    if (s.detail == Detail.syrup) _drip();
    _face(s, press);
  }

  Path _shape(List<Offset> pts) {
    final w = [for (final p in pts) _p(p)];
    final path = Path();
    Offset mid(int i) => (w[i % w.length] + w[(i + 1) % w.length]) / 2;
    path.moveTo(mid(0).dx, mid(0).dy);
    for (var i = 1; i <= w.length; i++) {
      final m = mid(i);
      final k = w[i % w.length];
      path.quadraticBezierTo(k.dx, k.dy, m.dx, m.dy);
    }
    return path..close();
  }

  void _blob(Offset c, double rx, double ry, double angle, Color color) => _c.drawPath(
        _shape([
          for (var i = 0; i < 12; i++)
            () {
              final a = i * pi / 6;
              final x = cos(a) * rx, y = sin(a) * ry;
              return c + Offset(x * cos(angle) - y * sin(angle), x * sin(angle) + y * cos(angle));
            }(),
        ]),
        Paint()..color = color,
      );

  void _stroke(List<Offset> pts, double width, Color color) {
    final path = Path()..moveTo(_p(pts.first).dx, _p(pts.first).dy);
    for (final p in pts.skip(1)) {
      final q = _p(p);
      path.lineTo(q.dx, q.dy);
    }
    _c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * _u
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  List<Offset> _line(Offset a, Offset b, [double bend = 0]) => [
        for (var i = 0; i <= 14; i++) Offset.lerp(a, b, i / 14)! + Offset(0, bend * sin(pi * i / 14)),
      ];

  void _scatter(int n, int seed, void Function(Offset at, Random r) draw, {double reach = .95, double keepFace = .42}) {
    final r = Random(seed);
    var made = 0;
    for (var tries = 0; made < n && tries < n * 12; tries++) {
      final at = Offset((r.nextDouble() * 2 - 1) * reach, (r.nextDouble() * 2 - 1) * reach);
      final d = at - piece.snack.face;
      if (d.dx.abs() < keepFace + .1 && d.dy.abs() < keepFace * .62) continue;
      draw(at, r);
      made++;
    }
  }

  void _details(Snack s) {
    final dark = _shade.withValues(alpha: .55);
    switch (s.detail) {
      case Detail.crimp:
        // The folded edge along the bottom and the fried blisters.
        for (var i = 0; i < 13; i++) {
          final x = -.9 + i * .15;
          _stroke([Offset(x, .6), Offset(x + .07, .82)], .035, dark);
        }
        _stroke(_line(const Offset(-1.05, .56), const Offset(1.05, .56), .03), .03, dark);
        _scatter(11, 3, (p, r) => _blob(p, .05 + r.nextDouble() * .05, .04 + r.nextDouble() * .03, r.nextDouble() * 3, _shade.withValues(alpha: .28)));
      case Detail.sesame:
        _scatter(20, 5, (p, r) => _blob(p, .055, .03, r.nextDouble() * 3, _trim.withValues(alpha: .85)));
      case Detail.layers:
        _c.drawPath(_shape([const Offset(-1.2, .5), ..._line(const Offset(-1.2, .46), const Offset(1.2, .46), .06), const Offset(1.2, 1.2), const Offset(-1.2, 1.2)]), Paint()..color = _trim);
        _stroke(_line(const Offset(-1.1, .74), const Offset(1.1, .74), .05), .16, _shade.withValues(alpha: .8));
        _scatter(26, 9, (p, r) {
          if (p.dy > .3) return;
          final a = r.nextDouble() * .8 - .4;
          _stroke([p, p + Offset(cos(a) * .28, sin(a) * .16)], .03, Color.lerp(_body, Colors.white, r.nextDouble() * .4)!.withValues(alpha: .7));
        });
        _scatter(10, 12, (p, r) {
          if (p.dy < -.25) _blob(p, .07, .045, r.nextDouble() * 3, piece.look == 0 ? const Color(0xFF7DB04A) : _trim);
        });
      case Detail.syrup:
        _scatter(9, 21, (p, r) => _blob(p, .055, .03, r.nextDouble() * 3, const Color(0xFFFFF1CF)));
      case Detail.carved:
        for (var i = 0; i < 14; i++) {
          final a = i * pi / 7;
          _stroke([Offset(cos(a), sin(a)) * .68, Offset(cos(a + .1), sin(a + .1)) * .86], .05, dark);
        }
        _stroke([for (var i = 0; i <= 40; i++) Offset(cos(i * pi / 20), sin(i * pi / 20)) * .6], .03, dark);
        _scatter(26, 4, (p, r) => _blob(p, .025, .025, 0, _trim));
      case Detail.spots:
        _scatter(12, 8, (p, r) => _blob(Offset(p.dx, p.dy * .8), .07 + r.nextDouble() * .1, .05 + r.nextDouble() * .05, r.nextDouble() * 3, _trim.withValues(alpha: .4)));
      case Detail.baklava:
        for (final k in [.34, .52, .7]) {
          _stroke([Offset(-1.14 + k * .2, k * .1), Offset(0, .94 - (.7 - k) * .5), Offset(1.14 - k * .2, k * .1)], .03, dark);
        }
        _scatter(18, 6, (p, r) {
          if (p.distance < .62 && p.dy < -.1) _blob(p, .06, .04, r.nextDouble() * 3, _trim);
        }, keepFace: .3);
      case Detail.wrinkles:
        for (final (y, b) in [(-.42, -.1), (-.24, -.08), (.3, .08), (.46, .08)]) {
          _stroke(_line(Offset(-.72, y), Offset(.72, y + .02), b), .03, dark);
        }
        _blob(const Offset(.96, 0), .1, .14, 0, _trim);
      case Detail.bumps:
        _scatter(26, 2, (p, r) => _blob(p, .06 + r.nextDouble() * .05, .05 + r.nextDouble() * .04, r.nextDouble() * 3, _shade.withValues(alpha: .35)));
        _scatter(12, 14, (p, r) => _blob(p, .055, .03, r.nextDouble() * 3, _trim));
      case Detail.wrapper:
        _c.drawPath(_shape(const [Offset(.5, -.9), Offset(1.3, -.9), Offset(1.3, .9), Offset(.62, .9), Offset(.52, .5), Offset(.64, .1), Offset(.5, -.3)]), Paint()..color = _trim);
        _stroke(const [Offset(.5, -.8), Offset(.5, -.3), Offset(.64, .1), Offset(.52, .5), Offset(.62, .8)], .03, dark);
        for (final y in [-.36, .02, .4]) {
          _stroke([Offset(.78, y), Offset(1, y)], .05, _shade.withValues(alpha: .5));
        }
      case Detail.spiral:
        for (var k = 0; k < 3; k++) {
          _stroke([
            for (var i = 0; i <= 90; i++) Offset(cos(i * .2 + k * 2.1), sin(i * .2 + k * 2.1)) * (.2 + i * .0088),
          ], .035, k == 1 ? _trim.withValues(alpha: .8) : dark);
        }
      case Detail.almond:
        _stroke(_line(const Offset(-1, .02), const Offset(1, .02)), .03, dark);
        _stroke([for (var i = 0; i <= 12; i++) Offset(0, -1 + i * .085)], .03, dark);
        _blob(const Offset(-.45, -.42), .2, .11, .5, _trim);
        _blob(const Offset(.45, -.42), .2, .11, -.5, _trim);
      case Detail.seeds:
        _stroke([for (final p in [const Offset(-1.02, -.4), const Offset(-.8, .24), const Offset(-.3, .62), const Offset(.3, .62), const Offset(.8, .24), const Offset(1.02, -.4)]) p], .2, _trim);
        _stroke([for (final p in [const Offset(-.88, -.4), const Offset(-.68, .16), const Offset(-.26, .48), const Offset(.26, .48), const Offset(.68, .16), const Offset(.88, -.4)]) p], .07, const Color(0xFFF7F3DC));
        for (final p in const [Offset(-.6, -.26), Offset(.6, -.26), Offset(-.46, .1), Offset(.46, .1), Offset(0, -.36)]) {
          _blob(p, .035, .055, 0, const Color(0xFF33171A));
        }
      case Detail.skin:
        for (final (x, y) in [(-.6, -.3), (-.2, .42), (.46, -.36), (.74, .18), (-.76, .2)]) {
          _stroke([Offset(x - .1, y), Offset(x + .1, y + .03)], .03, dark);
        }
        _blob(const Offset(.98, .02), .16, .3, 0, _trim);
      case Detail.ring:
        _scatter(34, 17, (p, r) {
          if (p.distance > .44) _blob(p, .055, .03, r.nextDouble() * 3, _trim);
        }, keepFace: .3);
      case Detail.threads:
        _stroke([const Offset(-1.02, .34), const Offset(-.86, -.3), const Offset(-.34, -.7), const Offset(.34, -.7), const Offset(.86, -.3), const Offset(1.02, .34)], .05, dark);
        for (var i = 0; i < 11; i++) {
          final a = pi + i * pi / 10;
          _stroke([Offset(cos(a) * .92, sin(a) * .7 + .1), Offset(cos(a) * 1.08, sin(a) * .86 + .1)], .035, dark);
        }
        _scatter(16, 23, (p, r) => _blob(p, .03, .03, 0, _shade.withValues(alpha: .4)));
    }
  }

  void _drip() {
    _c.drawPath(
      _shape(const [
        Offset(-.72, -.5), Offset(-.36, -.82), Offset(.1, -.9), Offset(.5, -.74), Offset(.78, -.42), Offset(.74, -.1), Offset(.62, -.02), Offset(.5, -.24), //
        Offset(.3, -.34), Offset(.14, -.3), Offset(.02, -.42), Offset(-.2, -.4), Offset(-.34, -.1), Offset(-.48, -.02), Offset(-.56, -.26),
      ]),
      Paint()..color = _trim.withValues(alpha: .82),
    );
    _stroke(const [Offset(-.4, -.62), Offset(-.1, -.74), Offset(.16, -.76)], .05, const Color(0x99FFFFFF));
  }

  void _stars() => _scatter(24, 31, (p, r) => _blob(p, .014 + r.nextDouble() * .024, .014 + r.nextDouble() * .024, 0, r.nextBool() ? Colors.white : _trim), keepFace: .3);

  void _dents() {
    for (final s in warp.presses) {
      final at = _p(s.at) + s.pull * (_u * .2);
      final r = .5 * _u;
      final area = Rect.fromCircle(center: at, radius: r);
      _c.drawCircle(
        at,
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            Color.lerp(_shade, Colors.black, .3)!.withValues(alpha: .55 * s.depth.clamp(0, 1)),
            _shade.withValues(alpha: .28 * s.depth.clamp(0, 1)),
            _shade.withValues(alpha: 0),
          ], stops: const [0, .55, 1]).createShader(area),
      );
    }
  }

  void _shine(Snack s, double press) {
    final top = s.outline.map((p) => p.dy).reduce(min);
    _blob(Offset(-.34, top + .26), .3, .09, -.32, Colors.white.withValues(alpha: .42 - .2 * press));
    _blob(Offset(.08, top + .2), .06, .045, 0, Colors.white.withValues(alpha: .4 - .2 * press));
  }

  void _face(Snack s, double press) {
    final f = s.face;
    final ink = piece.look == 2 ? Colors.white : const Color(0xFF3A1D12);
    final light = piece.look == 2 ? const Color(0xFF241553) : Colors.white;
    final small = s.detail == Detail.ring ? .62 : 1.0;
    Offset at(double x, double y) => f + Offset(x, y) * small;
    for (final side in [-1.0, 1.0]) {
      _blob(at(side * .44, .13), .1 * small, .065 * small, 0, const Color(0xFFFF7F86).withValues(alpha: .6));
      if (press > .4) {
        // Squeezed shut.
        _stroke([at(side * .36, -.08), at(side * .2, 0), at(side * .36, .08)], .05 * small, ink);
      } else {
        _blob(at(side * .28, 0), .075 * small, .1 * small, 0, ink);
        _blob(at(side * .28 - .025, -.045), .028 * small, .032 * small, 0, light);
      }
    }
    if (press > .4) {
      _blob(at(0, .15), .06 * small, (.05 + .05 * press) * small, 0, ink);
    } else {
      _stroke([for (var i = 0; i <= 8; i++) at(-.09 + i * .0225, .1 + .055 * sin(pi * i / 8))], .04 * small, ink);
    }
  }

  @override
  bool shouldRepaint(SquishyPainter old) => old.piece != piece || old.warp != warp || old.hidden != hidden;
}
