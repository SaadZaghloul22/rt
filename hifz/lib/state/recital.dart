import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../ear/ear.dart';
import '../ear/hearing.dart';
import '../ear/listener.dart';
import '../ear/match.dart';
import '../quran/quran.dart';

/// A passage of more words than [_window] is followed through a window that moves along with him: [_behind] words back, the rest ahead.
const _window = 500, _far = 350, _behind = 200;

enum Phase { opening, listening, checking, done, failed }

/// One recitation from "start" to the marks. Owns the microphone while it listens. He may pause it, and it may be as long as he likes.
class Recital extends ChangeNotifier {
  Recital({required Ear ear, required List<String> vocab, required this.text, bool open = false, this.given = 0, this.endsItself = false, this.onSlip}) : open = ValueNotifier(open) {
    _in = Hearing(ear, vocab, onWords: _follow, onFail: _lost, onQuiet: notifyListeners, onTick: (s) {
      if (endsItself) {
        if (s >= 1200) finish();
      } else if (s % 5 == 0 && _in.idle >= 180) {
        pause(); // he has gone away
      }
    });
  }

  final RangeText text;
  final int given; // so many words at the front were shown to him as the question
  final bool endsItself; // stops listening once the last word is said
  final VoidCallback? onSlip; // he has just slipped on a word
  late final Hearing _in;

  Phase phase = Phase.opening;
  String? error; // 'engine' or 'mic'
  /// What each word looks like now; [live] tells only the words that changed.
  late final List<ValueNotifier<Mark>> live = List.generate(text.length, (_) => ValueNotifier(Mark.none));
  final helped = <int>{};
  final helpedCount = ValueNotifier(0);

  /// Words he was told about while reciting.
  final told = <int>{};

  /// The verses are on the screen. What is said meanwhile is in [seen]: it was read, so it does not count as known by heart.
  final ValueNotifier<bool> open;
  final seen = <int>{};
  ValueNotifier<double> get level => _in.level;
  ValueNotifier<int> get seconds => _in.seconds;
  bool get tooQuiet => _in.tooQuiet;
  final reached = ValueNotifier(-1); // the furthest word said
  Judged? judged; // the marks, when it is done
  List<String> heard = const [];
  int cleared = 0;

  /// The microphone is closed until he goes on.
  bool get resting => _rests;
  bool _rests = false;

  /// Seconds from the end of a word to its appearing on the screen, for every word shown while he recited.
  final delays = <double>[];
  double? get delay => delays.length < 10 ? null : (delays.toList()..sort())[delays.length ~/ 2];

  late Passage _here = text.length <= _window ? text.passage : Passage(text.plain(0, _window)); // the window
  late Follower _follower = Follower(_here, given: given);
  int _from = 0, _passed = 0; // words of the passage, and heard words, before the window
  final _past = <(WordFit, Mark)>[]; // the marks of the passage before the window
  int? _at; // the word he is standing on
  final _checked = <int>{}, _right = <int>{}; // words heard again while he recites, and those that were right after all
  final _doubted = <int, int>{}; // words that failed one check, and how far he was then
  bool _gone = false;

  bool get _basmalaIsVerse => text.range.s == 1 && text.range.from == 1;

  Future<void> start() async {
    final ready = _in.start();
    phase = Phase.listening; // he can begin: what he says is heard as soon as the engine is there
    await Future<void>.value();
    if (!_gone) notifyListeners();
    await ready;
  }

  void pause() {
    if (phase != Phase.listening || _rests) return;
    _rests = true;
    _in.pause();
    notifyListeners();
  }

  void resume() {
    if (phase != Phase.listening || !_rests) return;
    _rests = false;
    _in.resume();
    notifyListeners();
  }

  void _lost(String why) {
    // the microphone was taken away (a call): he goes on when he can, a question is marked as far as he came
    if (why == 'mic' && phase == Phase.listening && _in.total > 3) return endsItself ? finish() : pause();
    _fail(why);
  }

  void _fail(String why) {
    if (_gone || phase == Phase.failed) return;
    _in.stop();
    error = why;
    phase = Phase.failed;
    notifyListeners();
  }

  Future<void> _follow(bool whole) async {
    final said = _in.said, words = [for (final w in said) w.text], sure = _in.kept.length, opening = openingLength(words, basmala: _basmalaIsVerse);
    final skipped = opening + _passed;
    if (skipped > words.length) return;
    heard = words.sublist(opening);
    final j = _follower.judge(words.sublist(skipped));
    _at = _from + j.last;
    if (await _check(j, said, skipped) && phase != Phase.listening) return;
    var far = -1, slipped = false;
    for (var i = 0; i < j.state.length; i++) {
      final n = _from + i; // its number in the whole passage
      var m = j.state[i];
      if (m.off && _right.contains(n)) m = Mark.soft;
      // the newest word may be only half said: it is shown when it is complete, or when the next one begins
      if (m.good && j.words[i].best < 1 && j.words[i].tries.every((t) => t.h + skipped >= math.max(sure, said.length - 1))) m = Mark.none;
      if (m != Mark.none) far = n;
      if (m.off && !_checked.contains(n)) m = Mark.none; // a slip is shown only once he has moved on and it was heard a second time
      final was = live[n].value;
      if (!whole && was.good && !m.good) continue; // a quick listen only adds words, it takes none away
      if (was == Mark.none && m != Mark.none) {
        if (open.value) seen.add(n);
        final t = j.words[i].tries;
        if (m.good && t.isNotEmpty) delays.add(math.max(0, _in.total - said[t.first.h + skipped].to));
      }
      if ((m == Mark.bad || m == Mark.miss) && told.add(n) && !told.contains(n - 1) && !told.contains(n + 1)) slipped = true; // a phrase left out is one slip
      live[n].value = m;
    }
    if (far > reached.value) reached.value = far;
    if (slipped) onSlip?.call();
    if (endsItself && j.state.last.good && (j.words.last.best == 1 || j.words.last.tries.any((t) => t.h + skipped < sure))) return finish();
    if (whole && j.last > _far && _from + _here.length < text.length) await _moveOn(j, sure - skipped);
  }

  /// Takes the window further: it begins again at a word that was surely heard, some way behind him. The marks before it stay as they are.
  Future<bool> _moveOn(Judged j, int sure) async {
    int? k;
    for (var i = j.last - _behind; i < j.last - 20 && k == null; i++) {
      final t = j.words[i].tries;
      if (j.state[i] == Mark.ok && t.length == 1 && t.first.h < sure && _here.forms[i].contains(heardKey(t.first.txt))) k = i;
    }
    if (k == null) return false; // soon there will be one
    final h = j.words[k].tries.first.h, end = _from + _here.length, words = heard;
    final next = await _here.on(k, text.plain(end, math.min(text.length, _from + k + _window)), [for (final w in words.skip(_passed + h)) heardKey(w)]);
    if (_gone) return false;
    for (var i = 0; i < k; i++) {
      final m = j.state[i];
      _past.add((j.words[i], m.off && _right.contains(_from + i) ? Mark.soft : m));
    }
    _from += k;
    _passed += h;
    _here = next;
    _follower = Follower(next);
    return true;
  }

  /// Before a word is called a slip, its place is heard again, twice. True when it had to wait for that.
  Future<bool> _check(Judged j, List<Heard> said, int skipped) async {
    final at0 = _from, fresh = [for (var i = 0; i < j.last - 2; i++) if (j.state[i].off && !_checked.contains(at0 + i) && at0 + j.last > (_doubted[at0 + i] ?? 0)) i];
    if (fresh.isEmpty) return false;
    final at = [for (final w in said.skip(skipped)) Span(w.from, w.to)];
    for (final d in doubts(j, at, _in.total)) {
      if (_gone || phase != Phase.listening) return true; // he has stopped: everything is checked once more at the end
      if (!fresh.any((i) => i >= d.first && i <= d.last)) continue;
      settle(j, _here, d, await _in.again(d.from, d.to));
      for (var i = d.first; i <= d.last; i++) {
        if (j.state[i].good) _right.add(at0 + i);
      }
    }
    for (final i in fresh) {
      // one more word is said before the last check, so the place is heard with more after it
      if (j.state[i].good || _doubted.containsKey(at0 + i)) {
        _checked.add(at0 + i);
      } else {
        _doubted[at0 + i] = at0 + j.last;
      }
    }
    return true;
  }

  /// Shows the verses, or hides them again.
  void look() {
    if (phase != Phase.listening && phase != Phase.opening) return;
    open.value = !open.value;
    if (!open.value || text.length == 0) return;
    final ayah = text.spots[math.min(_at ?? 0, text.length - 1)].ayah; // he has looked at the verse he is in
    for (var i = 0; i < text.length; i++) {
      if (text.spots[i].ayah == ayah && live[i].value == Mark.none) seen.add(i);
    }
  }

  /// Shows him the next hidden word.
  void hint() {
    if (phase != Phase.listening || open.value) return;
    for (var i = _at ?? given; i < text.length; i++) {
      if (live[i].value == Mark.none && !helped.contains(i)) {
        helped.add(i);
        helpedCount.value = helped.length;
        return;
      }
    }
  }

  void finish() {
    if (phase != Phase.listening) return;
    phase = Phase.checking;
    _in.stop();
    notifyListeners();
    unawaited(_close());
  }

  Future<void> _close() async {
    try {
      await _in.last();
      if (_gone || phase == Phase.failed) return;
      final said = _in.kept, words = [for (final w in said) w.text], opening = openingLength(words, basmala: _basmalaIsVerse);
      var skipped = math.min(words.length, opening + _passed);
      heard = words.sublist(opening);
      var j = judge(_here, words.sublist(skipped), given: _from == 0 ? given : 0);
      while (j.last > _window - 60 && _from + _here.length < text.length && await _moveOn(j, words.length)) {
        skipped = opening + _passed; // the phone was far behind him
        j = judge(_here, words.sublist(skipped));
      }
      if (_gone) return;
      final was = j.state.toList();
      // before marking anything, hear the doubtful places once more
      final at = [for (final w in said.skip(skipped)) Span(w.from, w.to)];
      for (final d in doubts(j, at, _in.total).take(20)) {
        if (_gone) return;
        cleared += settle(j, _here, d, await _in.again(d.from, d.to));
      }
      for (var i = 0; i < j.state.length; i++) {
        final n = _from + i;
        if (j.state[i].off && _right.contains(n)) j.state[i] = Mark.soft;
        if (was[i].off && j.state[i].good) told.remove(n); // he was right, the phone was wrong
        if (n < given && !j.state[i].good) j.state[i] = Mark.none;
        if (open.value && live[n].value == Mark.none && j.state[i] != Mark.none) seen.add(n);
      }
      final left = text.length - _from - j.state.length; // words the window never came to
      judged = Judged(
        [for (final (w, _) in _past) w, ...j.words, for (var i = 0; i < left; i++) WordFit()],
        [for (final (_, m) in _past) m, ...j.state, for (var i = 0; i < left; i++) Mark.none],
        j.extra,
        _from + j.last,
      );
    } catch (e) {
      debugPrint('check: $e');
      return _fail('engine');
    }
    if (_gone) return;
    _in.forget();
    phase = Phase.done;
    notifyListeners();
  }

  /// Said right only after the phone told him.
  Set<int> get mended => {for (final i in told) if (judged != null && judged!.state[i].good) i};

  @override
  void dispose() {
    _gone = true;
    _in.dispose();
    super.dispose();
  }
}
