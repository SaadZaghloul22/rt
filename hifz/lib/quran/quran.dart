import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../ear/match.dart';

/// The Quran text (Tanzil, Uthmani), exactly as published. Nothing here changes it.
class Quran {
  Quran._(this.suras);
  final List<Sura> suras;

  static Quran parse(String json) => Quran._([
        for (final (i, s) in (jsonDecode(json) as List).indexed) Sura(i + 1, s['n'] as String, s['e'] as String, List<String>.from(s['v'] as List)),
      ]);

  static Future<Quran> load() async => parse(await rootBundle.loadString('assets/data/quran.json', cache: false));

  Sura sura(int n) => suras[n - 1];

  /// The pieces (sura, from, to) of one of the thirty parts.
  List<Range> juz(int n) {
    final (s1, a1) = _juz[n - 1];
    final (s2, a2) = n < 30 ? _juz[n] : (115, 1);
    return [
      for (var s = s1; s < s2 || (s == s2 && a2 > 1); s++)
        Range(s, s == s1 ? a1 : 1, s == s2 ? a2 - 1 : sura(s).count),
    ];
  }
}

/// Where each part begins; checked against the ۞ marks of the text.
const _juz = [
  (1, 1), (2, 142), (2, 253), (3, 93), (4, 24), (4, 148), (5, 82), (6, 111), (7, 88), (8, 41), //
  (9, 93), (11, 6), (12, 53), (15, 1), (17, 1), (18, 75), (21, 1), (23, 1), (25, 21), (27, 56), //
  (29, 46), (33, 31), (36, 28), (39, 32), (41, 47), (46, 1), (51, 31), (58, 1), (67, 1), (78, 1),
];

class Sura {
  Sura(this.n, this.ar, this.en, this.verses);
  final int n;
  final String ar, en;
  final List<String> verses;
  int get count => verses.length;
  final _words = <int, List<QWord>>{};

  /// The basmala that opens the sura (not a verse of it): shown apart and not judged. Null for Al-Fatiha and At-Tawba.
  String? get basmala => n == 1 || n == 9 ? null : verses[0].split(' ').take(4).join(' ');

  /// The words of a verse, each with the pause signs that follow it.
  List<QWord> words(int ayah) => _words[ayah] ??= _split(ayah);

  List<QWord> _split(int ayah) {
    var parts = verses[ayah - 1].split(' ');
    if (ayah == 1 && basmala != null) parts = parts.sublist(4);
    final out = <QWord>[];
    var before = '';
    for (final t in parts) {
      if (_hasLetter(t)) {
        out.add(QWord(before + t, t));
        before = '';
      } else if (out.isEmpty) {
        before = '$t '; // ۞ before the first word
      } else {
        out.last = QWord('${out.last.shown} $t', out.last.plain);
      }
    }
    return out;
  }
}

bool _hasLetter(String t) {
  for (var i = 0; i < t.length; i++) {
    final c = t.codeUnitAt(i);
    if (c >= 0x621 && c <= 0x64A || c == 0x671) return true;
  }
  return false;
}

class QWord {
  const QWord(this.shown, this.plain);
  final String shown; // with its pause sign
  final String plain; // the word alone
}

/// Verses [from]..[to] of sura [s].
class Range {
  const Range(this.s, this.from, this.to);
  final int s, from, to;
  int get count => to - from + 1;
  @override
  bool operator ==(Object other) => other is Range && other.s == s && other.from == from && other.to == to;
  @override
  int get hashCode => Object.hash(s, from, to);
  String get code => '$s:$from:$to';
  static Range? read(String? c, Quran q) {
    final p = (c ?? '').split(':').map(int.tryParse).toList();
    if (p.length != 3 || p.contains(null)) return null;
    final (s, a, b) = (p[0]!, p[1]!, p[2]!);
    if (s < 1 || s > 114 || a < 1 || b < a || b > q.sura(s).count) return null;
    return Range(s, a, b);
  }
}

/// One word of a passage and where it lives.
class Spot {
  const Spot(this.ayah, this.index, this.word);
  final int ayah, index;
  final QWord word;
}

class RangeText {
  /// [most]: only the first so many words, for a verse too long to ask for at once.
  RangeText(Quran q, this.range, {int? most}) : sura = q.sura(range.s) {
    for (var a = range.from; a <= range.to; a++) {
      for (final (i, w) in sura.words(a).indexed) {
        if (most == null || spots.length < most) spots.add(Spot(a, i, w));
      }
    }
  }
  /// The words [from]..[to] alone, for a passage too long to compare as a whole.
  List<String> plain(int from, int to) => [for (final s in spots.getRange(from, to)) s.word.plain];

  final Range range;
  final Sura sura;
  final spots = <Spot>[];
  late final Passage passage = Passage(plain(0, length)); // made when it is first listened for, not when the page turns
  int get length => spots.length;

  /// Is this the last word of its verse?
  bool closes(int i) => spots[i].index == sura.words(spots[i].ayah).length - 1;

  /// Has this stretch at most so many words? Stops counting as soon as it knows.
  static bool fits(Quran q, Range r, int most) {
    var n = 0;
    for (var a = r.from; a <= r.to && n <= most; a++) {
      n += q.sura(r.s).words(a).length;
    }
    return n <= most;
  }

  static int countWords(Quran q, Range r) => [for (var a = r.from; a <= r.to; a++) q.sura(r.s).words(a).length].fold(0, (a, b) => a + b);
}
