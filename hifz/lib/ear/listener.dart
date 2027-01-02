/// Turns sound into words with times (a port of the measured tasmee/web/hear.js). Nothing is stored and nothing leaves the phone.
library;

import 'dart:math' as math;
import 'dart:typed_data';

const rate = 16000;
const _blank = 1024;

class Heard {
  final String text;
  final double from, to;
  const Heard(this.text, this.from, this.to);
  Heard later(double s) => Heard(text, from + s, to + s);
}

final _letter = RegExp('[\u0621-\u064A]');

/// [ids]: the most likely symbol of every moment. Repeats and blanks are dropped; '▁' starts a word.
List<Heard> decodeWords(List<int> ids, List<String> vocab, double seconds) {
  final step = seconds / math.max(1, ids.length), out = <Heard>[];
  var prev = -1, from = 0.0, to = 0.0;
  StringBuffer? cur;
  void close() {
    if (cur != null && _letter.hasMatch('$cur')) out.add(Heard('$cur', from, to));
    cur = null;
  }

  for (var t = 0; t < ids.length; t++) {
    final b = ids[t];
    if (b != _blank) {
      if (b != prev) {
        final piece = b >= 0 && b < vocab.length ? vocab[b] : '';
        if (piece != '<unk>' && piece != '<blank>') {
          if (piece.startsWith('▁') || cur == null) {
            close();
            cur = StringBuffer();
            from = t * step;
          }
          cur!.write(piece.replaceAll('▁', ''));
          to = (t + 1) * step;
        }
      } else if (cur != null) {
        to = (t + 1) * step;
      }
    }
    prev = b;
  }
  close();
  return out;
}

double loudness(Float32List pcm, int a, int b) {
  var s = 0.0;
  for (var i = a; i < b; i++) {
    s += pcm[i] * pcm[i];
  }
  return math.sqrt(s / math.max(1, b - a));
}

const _hop = 0.05; // seconds per loudness step

class _Quiet {
  final double low, long, at;
  const _Quiet(this.low, this.long, this.at);
}

/// The model hears best when a piece starts and ends in a pause, so the sound is cut where the reciter breathes: words before
/// the last pause are kept for good, and only what comes after it is heard again.
class Listener {
  Listener(this.run, this.vocab, {this.most = 18, this.enough = 11, this.pause = 0.3});

  /// Sound in, the most likely symbol of every moment out.
  final Future<List<int>> Function(Float32List pcm) run;
  final List<String> vocab;
  final double most, enough, pause;

  final kept = <Heard>[];
  List<Heard> pending = [];
  int gone = 0; // samples at the front that were let go: times still count from the start
  double _cut = 0;
  double _full = 0, _past = 0; // when the last full listen was, and the last breath it followed
  final _loud = <double>[];

  void _measure(Float32List all, int used) {
    const n = 800; // _hop * rate
    while ((_loud.length + 1) * n <= gone + used) {
      final a = _loud.length * n - gone;
      _loud.add(loudness(all, a, a + n));
    }
  }

  /// The quietest place between two times, and how long the quiet lasts there.
  _Quiet _quiet(double from, double to, double limit) {
    final a = math.max(0, (from / _hop).floor()), b = math.min(_loud.length - 1, (to / _hop).ceil());
    var low = double.infinity, at = a, run = 0, best = 0, mid = a.toDouble();
    for (var i = a; i <= b; i++) {
      if (_loud[i] < low) {
        low = _loud[i];
        at = i;
      }
      if (_loud[i] < limit) {
        run++;
        if (run > best) {
          best = run;
          mid = i - run / 2;
        }
      } else {
        run = 0;
      }
    }
    return _Quiet(low, best * _hop, ((best > 0 ? mid : at) + 0.5) * _hop);
  }

  Float32List _part(Float32List all, int used, double from, double to) =>
      Float32List.fromList(Float32List.sublistView(all, ((from * rate).floor() - gone).clamp(0, used), ((to * rate).floor() - gone).clamp(0, used)));

  double _total(int used) => (gone + used) / rate;

  Future<List<Heard>> _hear(Float32List pcm, double start) async =>
      [for (final w in decodeWords(await run(pcm), vocab, pcm.length / rate)) w.later(start)];

  /// Softer than this is silence.
  double _limit() {
    final recent = _loud.sublist(math.max(0, _loud.length - 600))..sort();
    return math.max(0.0012, (recent.isEmpty ? 0.0 : recent[(recent.length * 0.85).floor()]) * 0.1);
  }

  /// How long the quiet at the end has lasted.
  double silence() {
    final limit = _limit();
    var n = 0;
    while (n < _loud.length && _loud[_loud.length - 1 - n] < limit) {
      n++;
    }
    return n * _hop;
  }

  /// Is a full listen worth it now? After a breath, or when much has been said without one. Between them [glance] is enough.
  bool due(Float32List all, int used) {
    final total = _total(used);
    _measure(all, used);
    if (total - _full < 0.3) return false;
    if (total - _cut >= enough) return total - _full >= 1.2;
    final limit = _limit(), n = _loud.length, need = pause / _hop;
    var run = 0;
    for (var i = (_past / _hop).floor(); i < n; i++) {
      if (_loud[i] < limit) {
        run++;
      } else if (run >= need) {
        if (n - i < 0.5 / _hop) return false; // just starting again
        _past = i * _hop;
        return true;
      } else {
        run = 0;
      }
    }
    if (run * _hop < 0.75) return false;
    _past = total; // he has stopped
    return true;
  }

  /// Between two full listens: hears only the last few seconds, so the newest words are shown early. What is [kept] does not change.
  Future<void> glance(Float32List all, int used, {double tail = 4}) async {
    final total = _total(used);
    _measure(all, used);
    final limit = _limit();
    var i = (_cut / _hop).floor();
    while (i < _loud.length && _loud[i] < limit) {
      i++;
    }
    if (i >= _loud.length) return;
    var start = math.max(_cut, i * _hop - 0.25);
    if (total - start > tail + 1) start = _quiet(total - tail - 0.6, total - tail + 0.6, 0).at;
    final pcm = _part(all, used, start, total);
    if (pcm.length < rate * 0.5) return;
    final w = await _hear(pcm, start);
    final old = [for (final x in pending) if ((x.from + x.to) / 2 < start + 0.25) x], edge = old.isEmpty ? 0.0 : old.last.to;
    pending = [...old, for (final x in w) if ((x.from + x.to) / 2 > edge) x];
  }

  /// Hears one stretch again, from a quiet place to a quiet place.
  Future<List<String>> again(Float32List all, int used, double from, double to) async {
    final total = _total(used);
    if (from < gone / rate) return const []; // that sound is no longer there
    final a = from <= 0 ? 0.0 : _quiet(math.max(0, from - 1.2), from, 0).at, b = to >= total ? total : _quiet(to, math.min(total, to + 1.2), 0).at;
    final pcm = _part(all, used, a, b);
    if (pcm.length < rate * 0.4) return const [];
    return [for (final w in await _hear(pcm, a)) w.text];
  }

  /// [all] holds every sample since the start, the first [used] of them filled. [last]: the reciter has stopped.
  Future<void> step(Float32List all, int used, {bool last = false}) async {
    final total = _total(used);
    _measure(all, used);
    _full = total;
    for (;;) {
      final limit = _limit();
      var i = (_cut / _hop).floor(); // skip the silence in front
      while (i < _loud.length && _loud[i] < limit) {
        i++;
      }
      if (i >= _loud.length) {
        if (!last) _cut = math.max(_cut, total - 0.4);
        pending = [];
        return;
      }
      _cut = math.max(_cut, i * _hop - 0.25);
      final start = _cut, end = math.min(total, start + most), more = end < total - 0.05;
      final pcm = _part(all, used, start, end);
      if (pcm.length < rate * (last ? 0.25 : 0.8)) {
        pending = [];
        return;
      }
      final w = await _hear(pcm, start);
      if (last && !more) {
        kept.addAll(w);
        pending = [];
        _cut = total;
        return;
      }
      var k = 0, at = 0.0;
      final ends = _quiet(w.isEmpty ? start : w.last.to + 0.1, end, limit);
      if (w.isNotEmpty && ends.long >= 0.7) {
        k = w.length; // he has paused after the last word
        at = ends.at;
      }
      for (var j = w.length - 1; k == 0 && j > 0; j--) {
        final q = _quiet(w[j - 1].to, w[j].from, limit);
        if (q.long >= pause) {
          k = j;
          at = q.at;
        }
      }
      if (k == 0 && end - start >= enough) {
        var low = double.infinity;
        for (var j = 1; j < w.length; j++) {
          if (w[j].from > end - 1.2 || w[j].from < start + 3) continue;
          final q = _quiet(w[j - 1].to, w[j].from, limit);
          if (q.low < low) {
            low = q.low;
            k = j;
            at = q.at;
          }
        }
      }
      if (k > 0) {
        kept.addAll(w.sublist(0, k));
        _cut = at;
        pending = w.sublist(k);
        if (!more) return;
        continue;
      }
      pending = w;
      if (!more) return;
      kept.addAll(w); // no place to cut in a very long stretch
      pending = [];
      _cut = end;
    }
  }
}
