import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../ear/ear.dart';
import '../ear/hearing.dart';
import '../ear/match.dart';
import '../quran/quran.dart';
import 'recital.dart' show Phase;

/// Words [from]..[to] (not included) of the passage, learned together.
class Piece {
  const Piece(this.from, this.to);
  final int from, to;
  int get length => to - from;
}

const _pauses = '\u06D6\u06D7\u06DA\u06DB'; // the signs after which a reciter may stop

/// Cuts a passage into pieces that can be held at once: a verse each, short verses together, a long verse at its pause signs.
List<Piece> pieces(RangeText t, {int least = 4, int most = 15}) {
  final out = <Piece>[];
  var from = 0;
  for (var i = 0; i < t.length; i++) {
    final n = i + 1 - from, ends = t.closes(i), left = t.sura.words(t.spots[i].ayah).length - 1 - t.spots[i].index; // words left of this verse
    final pause = t.spots[i].word.shown.split('').any(_pauses.contains);
    if (i + 1 == t.length || (ends && n >= least) || (pause && n >= 8 && left >= 4) || (n >= most && left >= 4 && (left > most || n >= most + 7))) {
      out.add(Piece(from, i + 1));
      from = i + 1;
    }
  }
  // a last piece too short to stand alone belongs to the one before it
  if (out.length > 1 && out.last.length < 4 && out[out.length - 2].length + out.last.length <= most + 11) {
    final l = out.removeLast(), p = out.removeLast();
    out.add(Piece(p.from, l.to));
  }
  return out;
}

/// The ladder for every piece: read it, then with more and more of it hidden, then from memory, then together with the piece before it.
enum Rung {
  read(3),
  some(2),
  more(2),
  heart(2),
  link(1);

  const Rung(this.times);
  final int times;
}

/// Learning new verses: he repeats each piece, the words disappear little by little, and every step is heard.
class Drill extends ChangeNotifier {
  Drill({required Ear ear, required List<String> vocab, required this.text, int start = 0, this.onSlip, this.onPiece}) : all = pieces(text) {
    piece = start.clamp(0, all.length - 1);
    _in = Hearing(ear, vocab, onWords: _follow, onFail: _fail, onQuiet: notifyListeners);
    _round();
  }

  final RangeText text;
  final List<Piece> all;
  final VoidCallback? onSlip;
  final void Function(int piece)? onPiece; // moved on to this piece; all.length when everything is learned
  late final Hearing _in;

  Phase phase = Phase.opening;
  String? error;
  int piece = 0, done = 0;
  Rung rung = Rung.read;

  /// Every word is shown for this one time, because he asked.
  bool peek = false;

  /// How the last time went, for the line on the screen: null while nothing has been said yet.
  bool? went;
  int _falls = 0;

  late final List<ValueNotifier<Mark>> live = List.generate(text.length, (_) => ValueNotifier(Mark.none));
  ValueNotifier<double> get level => _in.level;
  bool get tooQuiet => _in.tooQuiet;

  /// The words of this round.
  late Piece now;
  late Passage _passage;
  late Follower _follower;
  bool _resting = false, _gone = false, _left = false;
  int _turn = 0;

  /// All the rungs of this piece: only the second piece and the ones after it have one before them to be joined to.
  List<Rung> get rungs => [for (final r in Rung.values) if (r != Rung.link || piece > 0) r];

  bool hidden(int i) {
    if (peek) return false;
    final at = i - now.from;
    return switch (rung) {
      Rung.read => false,
      Rung.some => at % 3 == 2,
      Rung.more => at % 3 != 0,
      Rung.heart || Rung.link => true,
    };
  }

  void _round() {
    _turn++;
    final p = all[piece];
    now = rung == Rung.link ? Piece(all[piece - 1].from, p.to) : p;
    _passage = Passage.of(text.passage.forms.sublist(now.from, now.to));
    _follower = Follower(_passage);
    for (var i = now.from; i < now.to; i++) {
      live[i].value = Mark.none;
    }
  }

  Future<void> start() async {
    await _in.start();
    if (_gone || phase != Phase.opening) return;
    phase = Phase.listening;
    notifyListeners();
  }

  void _fail(String why) {
    if (_gone || phase == Phase.failed || phase == Phase.done) return;
    _in.stop();
    error = why;
    phase = Phase.failed;
    notifyListeners();
  }

  Future<void> _follow(bool whole) async {
    if (_left) {
      _left = false; // he skipped a step: what was said before belongs to the step he left
      _in.restart(_in.total);
      return;
    }
    final said = _in.said, words = [for (final w in said) w.text], sure = _in.kept.length;
    final skipped = openingLength(words, basmala: text.range.s == 1 && text.range.from == 1);
    final j = _follower.judge(words.sublist(skipped)), n = now.length;
    final last = j.words.last, h = last.tries.isEmpty ? -1 : last.tries.first.h + skipped;
    final closed = j.state.last.good && (h < sure || (last.best == 1 && j.state.every((m) => m.good)));
    if (closed && j.state.any((m) => m.off)) {
      // he is at the end: hear the doubtful places a second time before calling them slips
      final at = [for (final w in said.skip(skipped)) Span(w.from, w.to)], turn = _turn;
      for (final d in doubts(j, at, _in.total)) {
        settle(j, _passage, d, await _in.again(d.from, d.to));
      }
      if (_gone || phase != Phase.listening || turn != _turn) return;
    }
    for (var i = 0; i < n; i++) {
      var m = j.state[i];
      if (m.off && !closed) m = Mark.none;
      if (m == Mark.near) m = Mark.soft; // a letter: not worth stopping him while he learns
      if (!whole && live[now.from + i].value.good && !m.good) continue;
      live[now.from + i].value = m;
    }
    if (!closed) return;
    final ok = [for (var i = now.from; i < now.to; i++) live[i].value].every((m) => m.good);
    _resting = true;
    went = ok;
    if (ok) {
      _falls = 0;
      _in.restart(said[h].to); // what he has already begun to say again belongs to the next time
      notifyListeners();
      await Future<void>.delayed(const Duration(milliseconds: 450)); // he sees the last word appear
      if (_gone || phase != Phase.listening) return;
      if (!peek) _up();
    } else {
      onSlip?.call();
      _in.restart(_in.total);
      notifyListeners();
      await Future<void>.delayed(const Duration(milliseconds: 1800)); // he looks at the word he missed
      if (_gone || phase != Phase.listening) return;
      if (++_falls >= 2 && rung.index > 0) {
        _falls = 0;
        rung = rung == Rung.link ? Rung.heart : Rung.values[rung.index - 1]; // twice in a row: a step easier
        done = math.max(0, rung.times - 1);
      }
    }
    peek = false;
    _round();
    _resting = false;
    notifyListeners();
  }

  /// One more time done: the next time, rung or piece.
  void _up() {
    if (++done < rung.times) return;
    done = 0;
    _next();
  }

  void _next() {
    final r = rungs, at = r.indexOf(rung);
    if (at + 1 < r.length) {
      rung = r[at + 1];
      return;
    }
    onPiece?.call(piece + 1);
    if (piece + 1 == all.length) {
      phase = Phase.done;
      _in.stop();
      return;
    }
    piece++;
    rung = Rung.read;
  }

  /// Shows the hidden words until this time is over.
  void show() {
    if (_resting || rung == Rung.read) return;
    peek = !peek;
    notifyListeners();
  }

  /// He knows this step already.
  void skip() {
    if (_resting || phase != Phase.listening) return;
    done = 0;
    went = null;
    _falls = 0;
    peek = false;
    _next();
    _left = phase == Phase.listening;
    _round();
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    _in.dispose();
    super.dispose();
  }
}
