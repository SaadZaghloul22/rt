import 'dart:math';
import 'dart:ui';

/// One finger on the squishy, or the mark it left behind while the foam rises back.
class Press {
  final Offset at;
  Offset pull = Offset.zero;
  double depth = 0;
  bool held = true;
  double _age = 0;
  double _from = 0;
  Offset _pullFrom = Offset.zero;

  Press(this.at);

  void release() {
    held = false;
    _age = 0;
    _from = depth;
    _pullFrom = pull;
  }

  /// [rise] is how many seconds the foam needs to come back.
  void tick(double dt, double rise) {
    if (held) {
      depth += (1 - depth) * (1 - exp(-dt * 9));
      return;
    }
    _age += dt;
    // The pull snaps back with a wobble, the dent fills slowly.
    final t = _age / rise;
    depth = _from * (t >= 1 ? 0 : pow(1 - t, 2.2).toDouble());
    pull = _pullFrom * (exp(-_age * 5) * cos(_age * 17));
  }

  bool get gone => !held && depth < .004 && pull.distance < .004;
}

/// The soft body: every point of a drawing goes through [apply], so outline, face and crumbs
/// all move together. Coordinates are units where the body is about 1 in radius.
class Warp {
  static const _reach = .52;
  static const _grab = .62;

  final presses = <Press>[];

  double get depth => presses.fold(0.0, (m, p) => max(m, p.depth));
  bool get still => presses.isEmpty;

  void tick(double dt, double rise) {
    for (final p in presses) {
      p.tick(dt, rise);
    }
    presses.removeWhere((p) => p.gone);
  }

  Offset apply(Offset p) {
    var out = p;
    for (final s in presses) {
      final d = p - s.at;
      final r = d.distance;
      final k = r / _reach;
      if (r > 1e-6) {
        // Foam pushed out of the dent: strongest just around the finger, nothing far away.
        out += d / r * (s.depth * .21 * k * exp(-k * k) * 2.33);
      }
      if (s.pull != Offset.zero) {
        final g = r / _grab;
        out += s.pull * exp(-g * g);
      }
    }
    // Squeezed foam settles a little: wider and lower.
    final sink = min(1.0, presses.fold(0.0, (m, s) => m + s.depth) / 2);
    return Offset(out.dx * (1 + .05 * sink), out.dy * (1 - .045 * sink) + .03 * sink);
  }
}
