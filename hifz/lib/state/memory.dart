import 'dart:convert';
import 'dart:io';

import '../ear/match.dart';
import '../quran/quran.dart';

int dayOf(DateTime t) => DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch ~/ 86400000;
DateTime dateOf(int day) {
  final u = DateTime.fromMillisecondsSinceEpoch(day * 86400000, isUtc: true);
  return DateTime(u.year, u.month, u.day);
}

/// How well one verse is held: each clean recitation (at most one a day) pushes the next review further away, a mistake brings it back to tomorrow.
class Hold {
  const Hold(this.step, this.due, this.day);
  final int step; // 0 = shaky
  final int due; // the day to review it
  final int day; // the last day it was recited
}

const gaps = [1, 3, 7, 14, 30, 60, 120];

/// A word the reciter slipped on.
class Slip {
  const Slip(this.times, this.day, this.clean);
  final int times, day;
  final int clean; // right this many times since
}

class SlipAt {
  const SlipAt(this.s, this.ayah, this.index, this.slip);
  final int s, ayah, index;
  final Slip slip;
}

class Session {
  const Session(this.day, this.range, this.said, this.good);
  final int day, said, good;
  final Range range;
}

/// What the reciter has recited, kept on the phone only.
class Memory {
  Memory([this.file]);
  final File? file;
  final holds = <int, Hold>{}; // sura * 1000 + verse
  final slips = <String, Slip>{}; // sura:verse:word
  final sessions = <Session>[];

  static int key(int s, int a) => s * 1000 + a;

  static Future<Memory> open(File file) async {
    final m = Memory(file);
    for (final f in [file, File('${file.path}.old')]) {
      try {
        if (await f.exists()) {
          m.read(await f.readAsString());
          return m;
        }
      } catch (_) {
        m._clear(); // a damaged file: try the copy before it
      }
    }
    return m;
  }

  void _clear() {
    holds.clear();
    slips.clear();
    sessions.clear();
  }

  void read(String text) {
    _clear();
    final j = jsonDecode(text) as Map<String, dynamic>;
    (j['h'] as Map<String, dynamic>).forEach((k, v) => holds[int.parse(k)] = Hold(v[0] as int, v[1] as int, v[2] as int));
    (j['w'] as Map<String, dynamic>).forEach((k, v) => slips[k] = Slip(v[0] as int, v[1] as int, v[2] as int));
    for (final v in j['s'] as List) {
      sessions.add(Session(v[0] as int, Range(v[1] as int, v[2] as int, v[3] as int), v[4] as int, v[5] as int));
    }
  }

  String write() => jsonEncode({
        'h': {for (final e in holds.entries) '${e.key}': [e.value.step, e.value.due, e.value.day]},
        'w': {for (final e in slips.entries) e.key: [e.value.times, e.value.day, e.value.clean]},
        's': [for (final s in sessions) [s.day, s.range.s, s.range.from, s.range.to, s.said, s.good]],
      });

  Future<void> _writing = Future.value();
  Future<void> save() {
    final f = file;
    if (f == null) return Future.value();
    final text = write();
    return _writing = _writing.then((_) async {
      final t = File('${f.path}.new');
      await t.writeAsString(text, flush: true);
      if (await f.exists()) await f.rename('${f.path}.old');
      await t.rename(f.path);
    }).catchError((_) {});
  }

  /// Takes in one recitation. [helped]: words that were shown to him as a hint. [seen]: words he read from the screen. Returns an undo.
  void Function() take(RangeText t, List<Mark> state, {Set<int> helped = const {}, Set<int> seen = const {}, required int today}) {
    final before = write();
    final byVerse = <int, List<int>>{};
    for (var i = 0; i < t.length; i++) {
      byVerse.putIfAbsent(t.spots[i].ayah, () => []).add(i);
    }
    var said = 0, good = 0;
    byVerse.forEach((ayah, at) {
      var clean = true, whole = at.length == t.sura.words(ayah).length;
      for (final i in at) {
        final m = state[i], k = '${t.range.s}:$ayah:${t.spots[i].index}';
        if (m == Mark.none) {
          whole = false;
          continue;
        }
        said++;
        if (m.good) good++;
        final old = slips[k];
        if (m.off || helped.contains(i)) {
          clean = false;
          slips[k] = Slip((old?.times ?? 0) + 1, today, 0);
        } else if (old != null && old.day != today && !seen.contains(i)) {
          if (old.clean >= 1) {
            slips.remove(k); // right on two different days: no longer a weak word
          } else {
            slips[k] = Slip(old.times, today, old.clean + 1);
          }
        }
      }
      if (clean && (!whole || at.any(seen.contains))) return; // stopped in the middle of the verse, or read it: nothing to learn from it
      final k = key(t.range.s, ayah), h = holds[k];
      if (!clean) {
        holds[k] = Hold(0, today + gaps[0], today);
      } else if (h == null || h.day != today) {
        // reciting early keeps the step unless the verse was due or new
        final step = h == null ? 1 : (today >= h.due ? h.step + 1 : h.step).clamp(1, gaps.length - 1);
        holds[k] = Hold(step, today + gaps[step], today);
      }
    });
    if (said > 0) sessions.add(Session(today, t.range, said, good));
    if (sessions.length > 400) sessions.removeRange(0, sessions.length - 400);
    return () => read(before);
  }

  /// He could not say it at all: the verse comes back tomorrow.
  void lapse(int s, int ayah, int today) => holds[key(s, ayah)] = Hold(0, today + gaps[0], today);

  bool held(int s, int a) => (holds[key(s, a)]?.step ?? 0) >= 1;
  /// Everything he holds, as unbroken stretches.
  List<Range> heldRanges(Quran q) {
    final out = <Range>[];
    for (final k in [for (final e in holds.entries) if (e.value.step >= 1) e.key]..sort()) {
      final s = k ~/ 1000, a = k % 1000;
      if (s < 1 || s > 114 || a < 1 || a > q.sura(s).count) continue;
      if (out.isNotEmpty && out.last.s == s && out.last.to == a - 1) {
        out.last = Range(s, out.last.from, a);
      } else {
        out.add(Range(s, a, a));
      }
    }
    return out;
  }

  int heldIn(Range r) => [for (var a = r.from; a <= r.to; a++) if (held(r.s, a)) a].length;
  int get heldCount => holds.values.where((h) => h.step >= 1).length;
  int dueCount(int day) => holds.values.where((h) => h.due <= day).length;

  /// The verses to review by [day], joined into passages of a comfortable length, the weakest first.
  List<Range> due(Quran q, int day, {int most = 180}) {
    final keys = [for (final e in holds.entries) if (e.value.due <= day) e.key]..sort();
    final out = <Range>[];
    for (final k in keys) {
      final s = k ~/ 1000, a = k % 1000;
      if (s < 1 || s > 114 || a < 1 || a > q.sura(s).count) continue;
      final l = out.isEmpty ? null : out.last;
      if (l != null && l.s == s && a - l.to <= 2 && RangeText.countWords(q, Range(s, l.from, a)) <= most) {
        out.last = Range(s, l.from, a);
      } else {
        out.add(Range(s, a, a));
      }
    }
    int weakest(Range r) => [for (var a = r.from; a <= r.to; a++) holds[key(r.s, a)]?.step ?? gaps.length].reduce((a, b) => a < b ? a : b);
    final order = {for (final (i, r) in out.indexed) r: (weakest(r), i)};
    return out..sort((a, b) => order[a]!.$1 != order[b]!.$1 ? order[a]!.$1 - order[b]!.$1 : order[a]!.$2 - order[b]!.$2);
  }

  /// Weak words, the most repeated first.
  List<SlipAt> weak() {
    final out = <SlipAt>[];
    slips.forEach((k, v) {
      final p = k.split(':').map(int.parse).toList();
      out.add(SlipAt(p[0], p[1], p[2], v));
    });
    out.sort((a, b) {
      final c = b.slip.times.compareTo(a.slip.times);
      if (c != 0) return c;
      final d = b.slip.day.compareTo(a.slip.day);
      return d != 0 ? d : key(a.s, a.ayah).compareTo(key(b.s, b.ayah));
    });
    return out;
  }

  Set<int> daysRecited() => {for (final s in sessions) s.day};

  /// Days in a row with a recitation, ending today or yesterday.
  int streak(int today) {
    final d = daysRecited();
    var at = d.contains(today) ? today : today - 1, n = 0;
    while (d.contains(at)) {
      n++;
      at--;
    }
    return n;
  }
}
