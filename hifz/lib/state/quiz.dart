import 'dart:math' as math;

import '../ear/finder.dart';
import '../quran/quran.dart';

/// One question: the first [given] words of the passage are shown, and he goes on from there.
class Ask {
  const Ask(this.text, this.given);
  final RangeText text;
  final int given;
}

/// Picks verses at random and shows just enough of each to know which verse it is.
class Quiz {
  Quiz(this.finder, this.scope, {math.Random? random}) : _random = random ?? math.Random();
  final Finder finder;
  final List<Range> scope;
  final math.Random _random;

  static const fewest = 5, most = 32; // words he says himself
  final _asked = <int>{};

  Quran get _q => finder.quran;

  /// How many words of the verse must be shown so that it can be no other place in the Quran; null when eight are not enough.
  int? shown(int s, int ayah) {
    final at = finder.startOf(s, ayah), end = s < 114 ? finder.startOf(s + 1, 1) : finder.length;
    for (var n = 3; n <= 8 && at + n <= end; n++) {
      if (finder.places(at, n) == 1) return n;
    }
    return null;
  }

  Ask? _ask(Range r, int ayah) {
    final given = shown(r.s, ayah);
    if (given == null) return null;
    var to = ayah, words = _q.sura(r.s).words(ayah).length;
    while (to < r.to && words < given + 12) {
      words += _q.sura(r.s).words(++to).length;
    }
    if (words < given + fewest) return null;
    return Ask(RangeText(_q, Range(r.s, ayah, to), most: given + most), given);
  }

  /// A new question, or null when nothing in the scope can be asked any more.
  Ask? next() {
    final all = [for (final r in scope) for (var a = r.from; a <= r.to; a++) if (!_asked.contains(r.s * 1000 + a)) (r, a)];
    while (all.isNotEmpty) {
      final (r, a) = all.removeAt(_random.nextInt(all.length));
      _asked.add(r.s * 1000 + a);
      final ask = _ask(r, a);
      if (ask == null) continue;
      _asked.addAll([for (var x = ask.text.range.from; x <= ask.text.range.to; x++) r.s * 1000 + x]); // the same verses are not asked twice
      return ask;
    }
    return null;
  }
}
