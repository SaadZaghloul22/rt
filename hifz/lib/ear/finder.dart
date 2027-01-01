/// Finds where in the Quran some heard words are. Everything happens on the phone.
library;

import 'dart:math' as math;

import '../quran/quran.dart';
import 'match.dart';

/// A place that fits what was heard.
class Place {
  const Place(this.s, this.ayah, this.index, this.fit);
  final int s, ayah, index;
  final double fit; // how many of the heard words are there
}

class Finder {
  Finder._(this.quran);
  final Quran quran;
  final _forms = <List<String>>[]; // the spellings of every word of the Quran, in order
  final _sura = <int>[], _ayah = <int>[], _index = <int>[];
  final _where = <String, List<int>>{};
  final _start = <int, int>{};

  /// Reads the whole Quran once (77 430 words), in small steps so the screen never stands still.
  static Future<Finder> build(Quran q) async {
    final f = Finder._(q), known = <String, List<String>>{};
    var n = 0;
    for (final sura in q.suras) {
      for (var a = 1; a <= sura.count; a++) {
        f._start[sura.n * 1000 + a] = f._forms.length;
        for (final (i, w) in sura.words(a).indexed) {
          final forms = known[w.plain] ??= spellings(w.plain);
          for (final k in forms) {
            (f._where[k] ??= []).add(f._forms.length);
          }
          f._forms.add(forms);
          f._sura.add(sura.n);
          f._ayah.add(a);
          f._index.add(i);
          if (++n % 1200 == 0) await Future<void>.delayed(Duration.zero);
        }
      }
    }
    return f;
  }

  int get length => _forms.length;
  int startOf(int s, int ayah) => _start[s * 1000 + ayah]!;

  /// In how many places of the Quran do the [n] words that begin at [at] stand one after another?
  int places(int at, int n) {
    var c = 0;
    for (final p in _where[_forms[at].first]!) {
      var k = 0;
      while (k < n && p + k < length && identical(_forms[p + k], _forms[at + k])) {
        k++;
      }
      if (k == n) c++;
    }
    return c;
  }

  /// The best places for these words, the best first. Each rare word that fits counts more than a common one.
  List<Place> find(List<String> heard, {int most = 5}) {
    final h = [for (final w in heard) heardKey(w)], n = h.length, votes = <int, double>{};
    for (final (i, k) in h.indexed) {
      final at = _where[k];
      if (at == null || k.isEmpty) continue;
      final w = math.log(length / at.length);
      for (final p in at) {
        votes[p - i] = (votes[p - i] ?? 0) + w;
      }
    }
    final sums = [for (final e in votes.entries) (e.key, e.value + .8 * ((votes[e.key - 1] ?? 0) + (votes[e.key + 1] ?? 0)))]..sort((a, b) => b.$2.compareTo(a.$2));
    final tried = <int>[], found = <(double, int)>[];
    for (final (d, _) in sums.take(40)) {
      if (tried.any((t) => (t - d).abs() <= 3)) continue;
      if (tried.length >= 10) break;
      tried.add(d);
      final a = math.max(0, d - 2), b = math.min(length, d + n + 3);
      if (b <= a) continue;
      final j = judge(Passage.of(_forms.sublist(a, b)), heard);
      var good = 0.0, first = -1;
      for (final (i, m) in j.state.indexed) {
        if (m.good) {
          good += m == Mark.ok ? 1 : .8;
          if (first < 0) first = i;
        } else if (first >= 0 && m != Mark.none) {
          good -= .5;
        }
      }
      if (first < 0) continue;
      // it begins where two words in a row fit: one word alone before that may be a chance
      for (var i = first; i + 1 < j.state.length; i++) {
        if (!j.state[i].good || !j.state[i + 1].good) continue;
        first = i;
        break;
      }
      found.add((good, a + first));
    }
    found.sort((x, y) => y.$1 != x.$1 ? y.$1.compareTo(x.$1) : x.$2 - y.$2);
    final keep = <(double, int)>[];
    for (final f in found) {
      if (!keep.any((k) => (k.$2 - f.$2).abs() <= n + 3)) keep.add(f);
    }
    return [for (final (fit, at) in keep.take(most)) Place(_sura[at], _ayah[at], _index[at], fit)];
  }

  /// Nearly every word fits the first place, and no other place comes close.
  static bool sure(List<Place> found, int words) =>
      found.isNotEmpty && found.first.fit >= math.max(3.6, .7 * words) && (found.length < 2 || found[1].fit <= found.first.fit - 1.5);
}
