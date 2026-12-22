// ignore_for_file: unnecessary_this
// The decorations of the biodata pages, in page units (595 x 842, an A4 sheet).
import 'pen.dart';

const pageW = 595.0;
const pageH = 842.0;

/// A straight run of small tiles around the page.
void _edge(Pen p, double inset, double scale, String kind, bool sides) {
  final w = (pageW / 2 - inset) / scale;
  final h = (pageH / 2 - inset) / scale;
  p.at(pageW / 2, inset, 180, scale, () {
    p.band(w, kind);
  });
  p.at(pageW / 2, pageH - inset, 0, scale, () {
    p.band(w, kind);
  });
  if (sides) {
    p.at(inset, pageH / 2, 90, scale, () {
      p.band(h, kind);
    });
    p.at(pageW - inset, pageH / 2, -90, scale, () {
      p.band(h, kind);
    });
  }
}

void _frame(Pen p, double inset, double w) {
  p.m(inset, inset);
  p.l(pageW - inset, inset);
  p.l(pageW - inset, pageH - inset);
  p.l(inset, pageH - inset);
  p.z();
  p.line(w);
}

/// Decorations by name. The seed changes the details, not the character.
Pen ornament(String kind, int seed) {
  final p = Pen(randFor(seed));
  p.stage('page');
  if (kind == 'corners') {
    for (final sx in [0.0, 1.0]) {
      for (final sy in [0.0, 1.0]) {
        // Smaller below, where the last lines of the text are.
        p.at(sx * pageW, sy * pageH, 0, 1, () {
          mandala(p, sy == 0 ? 118 : 74, false, false);
        });
      }
    }
    _frame(p, 13, 2.2);
    _frame(p, 19, .8);
  } else if (kind == 'roses') {
    // Both on the side where lines end; the page is mirrored for Urdu and Arabic.
    vine(p, [pageW + 10, 250, 522, 170, 542, 92, 486, 36, 420, 18, 350, -12], .52, false);
    vine(p, [pageW + 12, pageH - 170, 556, pageH - 116, 560, pageH - 62, 500, pageH - 26, 420, pageH - 32, 330, pageH - 6], .4, false);
    p.stage('line');
    _frame(p, 16, 1);
  } else if (kind == 'bands') {
    _edge(p, 0, .8, 'thick', false);
    _edge(p, 12, .82, 'petals', false);
    _edge(p, 38, .8, 'dots', false);
  } else if (kind == 'tiles') {
    _frame(p, 9, 2);
    _edge(p, 12, .62, 'diamonds', true);
    for (final sx in [0.0, 1.0]) {
      for (final sy in [0.0, 1.0]) {
        p.at(sx * (pageW - 48) + 24, sy * (pageH - 48) + 24, 0, 1, () {
          p.m(-15, -15);
          p.l(15, -15);
          p.l(15, 15);
          p.l(-15, 15);
          p.z();
          p.cut();
          p.m(-13, -13);
          p.l(13, -13);
          p.l(13, 13);
          p.l(-13, 13);
          p.z();
          p.line(1.6);
          p.ring(8, 2, 0, () {
            p.petal(9, 2.8, 'full');
          });
        });
      }
    }
    _frame(p, 38, 1.6);
  } else if (kind == 'arch') {
    // A mosque niche: straight sides, then two curves that meet in a point.
    for (final k in [0.0, 1.0, 2.0]) {
      final i = 16 + k * 7;
      p.m(i, pageH - i);
      p.l(i, 178);
      p.k(i, 118, 96 + k * 2, 92 + k * 6, 176, 74 + k * 7);
      p.k(236, 60 + k * 7, 276, 44 + k * 7, pageW / 2, 14 + k * 9);
      p.k(pageW - 276, 44 + k * 7, pageW - 236, 60 + k * 7, pageW - 176, 74 + k * 7);
      p.k(pageW - 96 - k * 2, 92 + k * 6, pageW - i, 118, pageW - i, 178);
      p.l(pageW - i, pageH - i);
      p.z();
      p.line(k == 0 ? 2.6 : .9);
    }
    for (final s in [0.0, 1.0]) {
      p.at(s * pageW, 0, 0, 1, () {
        mandala(p, 82, false, false);
      });
    }
    p.at(pageW / 2, pageH - 30, 0, .72, () {
      p.band(376, 'petals');
    });
  } else if (kind == 'paisley') {
    for (final s in [-1.0, 1.0]) {
      p.at(pageW / 2 + s * 236, 92, s * 10, 1, () {
        p.paisley(62, -s, 'flower');
      });
      p.at(pageW / 2 + s * 236, pageH - 92, 180 - s * 10, 1, () {
        p.paisley(62, s, 'flower');
      });
    }
    p.stage('line');
    _frame(p, 12, 1.8);
    _frame(p, 17, .7);
  } else if (kind == 'garden') {
    for (final s in [-1.0, 1.0]) {
      vine(p, [pageW / 2 + s * 285, 860, pageW / 2 + s * 262, 760, pageW / 2 + s * 286, 660, pageW / 2 + s * 268, 560], .4, false);
      vine(p, [pageW / 2 + s * 285, -18, pageW / 2 + s * 262, 82, pageW / 2 + s * 286, 182, pageW / 2 + s * 268, 282], .4, false);
    }
  } else if (kind == 'lotus') {
    for (final s in [0.0, 1.0]) {
      p.at(pageW / 2, s * pageH, s == 0 ? 180 : 0, 1, () {
        p.lotus(74, 'shade');
        for (final k in [-1.0, 1.0]) {
          p.at(k * 74, 0, k * 90, 1, () {
            for (var i = 0; i < 4; i++) {
              p.push();
              p.move(-8 * k, -i * 50.0);
              p.petal(44, 9, i % 2 == 0 ? 'full' : 'double');
              p.pop();
            }
          });
        }
      });
    }
    _frame(p, 11, 1.2);
  } else if (kind == 'line') {
    _frame(p, 22, 1);
  }
  return p;
}
