/// Compares what the phone heard with the fixed Quran text, word by word.
/// The Quran text is only read here, never changed. A port of the measured checker (tasmee/web/match.js);
/// test/match_test.dart checks that both give the same answer on real recitations.
library;

import 'dart:typed_data';

enum Mark { none, ok, soft, near, bad, miss }

extension MarkKind on Mark {
  bool get good => this == Mark.ok || this == Mark.soft;
  bool get off => this == Mark.near || this == Mark.bad || this == Mark.miss;
}

final _letter = RegExp('[\u0621-\u064A]');

/// A letter written twice in a row counts once.
String _single(String s) {
  final out = <int>[];
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (out.isEmpty || out.last != c) out.add(c);
  }
  return out.length == s.length ? s : String.fromCharCodes(out);
}

/// Spelling key: letters only, with the differences that are spelling and not sound folded together.
/// Written out letter by letter: a passage asks for it some ten thousand times before it can be recited.
String heardKey(String s) {
  final out = <int>[];
  for (var i = 0; i < s.length; i++) {
    final c = switch (s.codeUnitAt(i)) {
      0x622 || 0x623 || 0x625 || 0x671 => 0x627, // أ إ آ ٱ
      0x624 || 0x626 || 0x621 || 0x640 => 0, // ؤ ئ ء and the stretching line
      0x649 => 0x64A, // ى
      0x629 => 0x647, // ة
      final x => x >= 0x621 && x <= 0x64A ? x : 0, // vowel signs, pause signs and everything that is not a letter
    };
    if (c != 0 && (out.isEmpty || out.last != c)) out.add(c);
  }
  if (out.length > 1 && out.last == 0x627 && out[out.length - 2] == 0x648) out.removeLast(); // وا at the end
  return String.fromCharCodes(out);
}

/// يا + أيها = يأيها
String _join(String a, String b) => _single(a + b);

List<String> heardWords(String text) => [for (final w in text.split(RegExp(r'\s+'))) if (_letter.hasMatch(w)) w];

final _silentAlef = RegExp('ا\u06DF');
final _small = RegExp('[\u064B-\u0653\u0655-\u065F\u06D6-\u06E4\u06E7-\u06ED\u0640\uFEFF]');

/// Every ordinary spelling of one word of the Uthmani text (small alef written or not, and so on).
List<String> spellings(String u) {
  var forms = <String>[''];
  void add(List<String> opts) {
    final next = [for (final f in forms) for (final o in opts) f + o];
    forms = next.length > 64 ? next.sublist(0, 64) : next;
  }

  // fatha is kept for a moment, only to tell وَٰ from وٰ
  final c = u.replaceAll(_silentAlef, '\u0001').replaceAllMapped(_small, (m) => m[0] == '\u064E' ? '\u064E' : '').split('');
  for (var i = 0; i < c.length; i++) {
    final x = c[i], n = i + 1 < c.length ? c[i + 1] : '';
    switch (x) {
      case '\u0001': // written but not said: مِا۟ئَة
        add(const ['ا', '']);
      case '\u0654': // hamza above the line
        add(const ['', 'ا', 'ي']);
      case '\u064E':
        break;
      case 'و' when n == '\u0670': // الصلوٰة
        add(const ['ا', 'و']);
        i++;
      case 'ى' when n == '\u0670': // هدىٰ، هدىٰهم
        add(const ['ي', 'ا']);
        i++;
      case '\u0670':
        add(const ['', 'ا']);
      case '\u06E5':
        add(const ['', 'و']);
      case '\u06E6':
        add(const ['', 'ي']);
      default:
        add([x]);
    }
  }
  final out = <String>{};
  for (final f in forms) {
    final k = heardKey(f);
    out.add(k);
    if (k.endsWith('ت')) out.add(_join(k.substring(0, k.length - 1), 'ه'));
    if (k.endsWith('ا') && k.length > 2) out.add(_join(k.substring(0, k.length - 1), 'ي'));
  }
  return out.toList();
}

int _lev(String a, String b) {
  final n = b.length;
  var p = List<int>.generate(n + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final q = List<int>.filled(n + 1, i);
    final x = a.codeUnitAt(i - 1);
    for (var j = 1; j <= n; j++) {
      var v = p[j - 1] + (x == b.codeUnitAt(j - 1) ? 0 : 1);
      if (p[j] + 1 < v) v = p[j] + 1;
      if (q[j - 1] + 1 < v) v = q[j - 1] + 1;
      q[j] = v;
    }
    p = q;
  }
  return p[n];
}

/// 1 = same word, 0 = nothing alike.
double alike(List<String> forms, String h) {
  var best = 0.0;
  for (final f in forms) {
    if (f == h) return 1;
    final m = f.length > h.length ? f.length : h.length;
    if (m == 0) continue;
    final r = 1 - _lev(f, h) / m;
    if (r > best) best = r;
  }
  return best;
}

const _skip = 1.1, _skipMax = 7.0, _extra = 0.9, _back = 2.2;
double _worth(double r) => r == 1 ? 2 : r >= 0.6 ? 2 * r - 0.5 : r >= 0.45 ? 0 : -1.3;

class Try {
  final int h; // which heard word
  final double r;
  final String txt;
  const Try(this.h, this.r, this.txt);
}

class WordFit {
  double best = 0;
  final tries = <Try>[];
  bool skipped = false;
}

class Judged {
  final List<WordFit> words;
  final List<Mark> state;
  final int extra; // words that are not in the text
  final int last; // the word he is standing on (1-based, 0 = not started)
  Judged(this.words, this.state, this.extra, this.last);
}

/// Remembers how alike each heard word is to each word of the passage, so following a long recitation stays quick.
class Passage {
  Passage(List<String> text) : forms = [for (final t in text) spellings(t)];
  Passage.of(this.forms);
  final List<List<String>> forms;
  final _seen = <String, Float64List>{};
  final _both = <String, Float64List>{};

  int get length => forms.length;

  Float64List row(String h) => _seen[h] ??= Float64List.fromList([for (final f in forms) alike(f, h)]);

  /// One heard word that covers expected words e-1 and e (the machine glued them).
  Float64List glued(String h) => _both[h] ??= Float64List.fromList([
        0,
        for (var e = 1; e < forms.length; e++) _bothOf(forms[e - 1], forms[e], h),
      ]);

  /// The passage [by] words further on, with [more] at its end. What was compared already with the heard words [h] is taken over,
  /// and the rest is done in small steps, so the screen never stands still.
  Future<Passage> on(int by, List<String> more, List<String> h) async {
    final p = Passage.of([...forms.sublist(by), for (final t in more) spellings(t)]), known = length - by, c = Stopwatch()..start();
    Future<void> breathe() async {
      if (c.elapsedMilliseconds < 5) return;
      await Future<void>.delayed(Duration.zero);
      c.reset();
    }

    Future<void> one(String w) async {
      if (p._seen.containsKey(w)) return;
      final old = _seen[w];
      p._seen[w] = Float64List.fromList([for (var e = 0; e < p.length; e++) old != null && e < known ? old[e + by] : alike(p.forms[e], w)]);
      await breathe();
    }

    for (var i = 0; i < h.length; i++) {
      final w = h[i];
      await one(w);
      if (i > 0 && (h[i - 1].length <= 3 || w.length <= 3)) await one(_join(h[i - 1], w));
      if (w.length < 5 || p._both.containsKey(w)) continue;
      final old = _both[w];
      p._both[w] = Float64List.fromList([0, for (var e = 1; e < p.length; e++) old != null && e < known ? old[e + by] : _bothOf(p.forms[e - 1], p.forms[e], w)]);
      await breathe();
    }
    return p;
  }

  static double _bothOf(List<String> a, List<String> b, String h) {
    var best = 0.0;
    for (final x in a) {
      for (final y in b) {
        final z = _join(x, y);
        if (z == h) return 1;
        final r = 1 - _lev(z, h) / (z.length > h.length ? z.length : h.length);
        if (r > best) best = r;
      }
    }
    return best;
  }
}

class _Ways {
  _Ways(Float64List row, int m)
      : val = Float64List(m + 1),
        from = Int32List(m + 1) {
    var run = -1e9, runAt = 0, far = -1e9, farAt = 0;
    for (var e = 1; e <= m; e++) {
      run -= _skip;
      if (row[e - 1] > run) {
        run = row[e - 1];
        runAt = e - 1;
      }
      if (row[e - 1] - _skipMax > far) {
        far = row[e - 1] - _skipMax;
        farAt = e - 1;
      }
      if (run >= far) {
        val[e] = run;
        from[e] = runAt;
      } else {
        val[e] = far;
        from[e] = farAt;
      }
    }
    var back = -1e9, backAt = 0;
    for (var e = m; e >= 1; e--) {
      if (row[e] - _back > back) {
        back = row[e] - _back;
        backAt = e;
      }
      if (back > val[e]) {
        val[e] = back;
        from[e] = backAt;
      }
    }
  }
  final Float64List val; // best way to arrive at word e: the next word, skipping ahead, or going back
  final Int32List from;
}

const _kExtra = 0, _kWord = 1, _kPair = 2, _kTwo = 3;

/// Follows the reciter through the text. He may repeat a phrase, go back and correct himself, skip or add words.
/// [given]: this many words at the front were said for him, so he may begin after any of them.
Judged judge(Passage p, List<String> heard, {int given = 0}) => Follower(p, given: given).judge(heard);

/// Asked again and again while he recites, it works only on the words that are new since the last time.
class Follower {
  Follower(this.p, {this.given = 0});
  final Passage p;
  final int given;
  final _h = <String>[];
  final _s = <Float64List>[];
  final _kind = <Uint8List>[];
  final _came = <Int32List>[];
  final _ways = <_Ways?>[];
  final _pairs = <Float64List?>[];

  _Ways _way(int i) => _ways[i] ??= _Ways(_s[i], p.length);

  void _hear(List<String> h) {
    final m = p.length;
    if (_s.isEmpty) {
      _s.add(Float64List(m + 1)
        ..fillRange(given + 1, m + 1, -1e9));
      _kind.add(Uint8List(0));
      _came.add(Int32List(0));
      _ways.add(null);
      _pairs.add(null);
    }
    var same = 0;
    while (same < h.length && same < _h.length && h[same] == _h[same]) {
      same++;
    }
    _h.length = same;
    _s.length = _kind.length = _came.length = _ways.length = _pairs.length = same + 1;
    for (var i = same + 1; i <= h.length; i++) {
      final w = h[i - 1], one = p.row(w), prev = _s[i - 1], cur = Float64List(m + 1), a = _way(i - 1);
      final kind = Uint8List(m + 1), came = Int32List(m + 1);
      final pair = i > 1 && (h[i - 2].length <= 3 || w.length <= 3) ? p.row(_join(h[i - 2], w)) : null; // يا + قوم
      final b = pair == null ? null : _way(i - 2);
      final two = w.length >= 5 ? p.glued(w) : null;
      for (var e = 0; e <= m; e++) {
        var best = prev[e] - _extra, k = _kExtra, f = e;
        if (e > 0) {
          final v = a.val[e] + _worth(one[e - 1]);
          if (v > best) {
            best = v;
            k = _kWord;
            f = a.from[e];
          }
          if (pair != null && pair[e - 1] >= 0.75) {
            final v2 = b!.val[e] + _worth(pair[e - 1]) + 0.2;
            if (v2 > best) {
              best = v2;
              k = _kPair;
              f = b.from[e];
            }
          }
          // the last word shown to him and his first one are not one word when his own was heard as it is
          if (e > 1 && two != null && two[e - 1] >= 0.8 && !(e - 1 == given && one[e - 1] == 1)) {
            final v3 = a.val[e - 1] + 2 * _worth(two[e - 1]);
            if (v3 > best) {
              best = v3;
              k = _kTwo;
              f = a.from[e - 1];
            }
          }
        }
        cur[e] = best;
        kind[e] = k;
        came[e] = f;
      }
      _h.add(w);
      _s.add(cur);
      _kind.add(kind);
      _came.add(came);
      _ways.add(null);
      _pairs.add(pair);
    }
  }

  Judged judge(List<String> heard) {
    final h = [for (final w in heard) heardKey(w)];
    _hear(h);
    return _read(p, heard, h, _s, _kind, _came, _pairs);
  }
}

Judged _read(Passage p, List<String> heard, List<String> h, List<Float64List> s, List<Uint8List> kind, List<Int32List> came, List<Float64List?> pairs) {
  final n = h.length, m = p.length;
  var e = 0;
  for (var k = 0; k <= m; k++) {
    if (s[n][k] >= s[n][e]) e = k;
  }
  final last0 = e;
  final path = <(int, int, int)>[]; // heard word, kind, expected word
  for (var i = n; i > 0;) {
    path.add((i, kind[i][e], e));
    final f = came[i][e];
    i -= kind[i][e] == _kPair ? 2 : 1;
    e = f;
  }
  final words = List.generate(m, (_) => WordFit());
  void hit(int idx, int i, double r, String txt) {
    final w = words[idx - 1];
    w.tries.add(Try(i - 1, r, txt));
    if (r > w.best) w.best = r;
  }

  var extra = 0, reached = e; // not 0 only when the first words were given
  for (final (i, k, to) in path.reversed) {
    if (k == _kExtra) {
      extra++;
      continue;
    }
    if (k == _kWord) hit(to, i, p.row(h[i - 1])[to - 1], heard[i - 1]);
    if (k == _kPair) hit(to, i, pairs[i]![to - 1], '${heard[i - 2]} ${heard[i - 1]}');
    if (k == _kTwo) {
      final r = p.glued(h[i - 1])[to - 1];
      hit(to - 1, i, r, heard[i - 1]);
      hit(to, i, r, heard[i - 1]);
    }
    if (to > reached) {
      for (var j = reached + 1; j < to - (k == _kTwo ? 1 : 0); j++) {
        words[j - 1].skipped = true;
      }
      reached = to;
    }
  }
  return Judged(words, [for (var i = 0; i < m; i++) _mark(p.forms[i], words[i])], extra, last0);
}

Mark _mark(List<String> forms, WordFit w) {
  if (w.tries.isEmpty) return w.skipped ? Mark.miss : Mark.none;
  if (w.best == 1) return Mark.ok;
  final h = heardKey(w.tries.firstWhere((x) => x.r == w.best).txt);
  if (h.isNotEmpty && forms.any((f) => f.length > h.length && f.startsWith(h))) return Mark.soft; // only its beginning was heard: no reason to blame
  if (w.best < 0.5) return Mark.bad;
  return _changed(forms, h) ? Mark.near : Mark.soft;
}

/// The nearest spelling differs by a changed letter, or by و / ف at the front: worth a look, unlike a letter the machine dropped.
bool _changed(List<String> forms, String h) {
  var d = 1 << 20, f = '';
  for (final x in forms) {
    final v = _lev(x, h);
    if (v < d || (v == d && x.length == h.length)) {
      d = v;
      f = x;
    }
  }
  if (f.length == h.length) return true;
  bool front(String a, String b) => (a.startsWith('و') || a.startsWith('ف')) && a.substring(1) == b;
  return d == 1 && (front(f, h) || front(h, f));
}

class Span {
  final double from, to;
  const Span(this.from, this.to);
}

class Doubt {
  Doubt(this.first, this.last);
  final int first;
  int last;
  double from = 0, to = 0;
}

/// The stretches worth a second listen after the reciter stops: around every word that would be marked.
/// [at] is when each heard word was said.
List<Doubt> doubts(Judged j, List<Span> at, double total, {int side = 4}) {
  Span? time(int i, int dir) {
    var n = 0;
    for (; i >= 0 && i < j.state.length; i += dir) {
      final t = j.words[i].tries;
      if (j.state[i].good && t.isNotEmpty && ++n >= side) return at[(dir < 0 ? t.first : t.last).h];
    }
    return null;
  }

  final out = <Doubt>[];
  for (var i = 0; i < j.state.length; i++) {
    if (!j.state[i].off) continue;
    if (out.isNotEmpty && i - out.last.last <= side) {
      out.last.last = i;
    } else {
      out.add(Doubt(i, i));
    }
  }
  for (final d in out) {
    d.from = time(d.first - 1, -1)?.from ?? 0;
    d.to = time(d.last + 1, 1)?.to ?? total;
  }
  return [for (final d in out) if (d.to - d.from > 0.5 && d.to - d.from < 24) d];
}

/// A word that is heard right the second time was right. The second listen can only clear a word, never blame one.
int settle(Judged j, Passage p, Doubt d, List<String> heard) {
  final a = d.first > 8 ? d.first - 8 : 0, b = d.last + 9 < p.length ? d.last + 9 : p.length;
  final k = judge(Passage.of(p.forms.sublist(a, b)), heard);
  var n = 0;
  for (var i = d.first; i <= d.last; i++) {
    if (j.state[i].off && k.state[i - a].good) {
      j.state[i] = Mark.soft;
      n++;
    }
  }
  return n;
}

final _opening = [
  for (final t in ['أعوذ بالله من الشيطان الرجيم', 'بسم الله الرحمن الرحيم']) [for (final w in t.split(' ')) [heardKey(w)]]
];

/// How many of the first heard words are the opening (أعوذ بالله، والبسملة), which is not part of the verses.
/// [basmala]: the passage itself begins with the basmala as a verse (Al-Fatiha).
int openingLength(List<String> heard, {required bool basmala}) {
  bool same(List<List<String>> o, int at) {
    if (heard.length < at + o.length) return false;
    var n = 0.0;
    for (var i = 0; i < o.length; i++) {
      n += alike(o[i], heardKey(heard[at + i]));
    }
    return n / o.length > 0.75;
  }

  var at = 0;
  if (same(_opening[0], at)) at += _opening[0].length;
  if (!basmala && same(_opening[1], at)) at += _opening[1].length;
  return at;
}
