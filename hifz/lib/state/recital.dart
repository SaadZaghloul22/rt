import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../ear/ear.dart';
import '../ear/listener.dart';
import '../ear/match.dart';
import '../quran/quran.dart';

enum Phase { opening, listening, checking, done, failed }

/// One recitation from "start" to the marks. Owns the microphone while it listens.
class Recital extends ChangeNotifier {
  Recital({required this.ear, required this.modelPath, required this.vocab, required this.text, this.longest = const Duration(minutes: 20)});

  final Ear ear;
  final String modelPath;
  final List<String> vocab;
  final RangeText text;
  final Duration longest;

  Phase phase = Phase.opening;
  String? error; // 'engine' or 'mic'
  /// What each word looks like now; [live] tells only the words that changed.
  late final List<ValueNotifier<Mark>> live = List.generate(text.length, (_) => ValueNotifier(Mark.none));
  final helped = <int>{};
  final helpedCount = ValueNotifier(0);
  final level = ValueNotifier(0.0);
  final seconds = ValueNotifier(0);
  final reached = ValueNotifier(-1); // the furthest word said
  bool tooQuiet = false;
  Judged? judged;
  List<String> heard = const [];
  int cleared = 0;

  late final Listener _listener = Listener(ear.hear, vocab);
  Float32List _sound = Float32List(rate * 60);
  int _used = 0, _seen = 0, _skipped = 0;
  double _peak = 0;
  bool _busy = false, _gone = false;
  StreamSubscription<Float32List>? _mic;
  Timer? _clock;

  bool get _basmalaIsVerse => text.range.s == 1 && text.range.from == 1;

  Future<void> start() async {
    try {
      await ear.open(modelPath);
    } catch (e) {
      debugPrint('engine: $e');
      return _fail('engine');
    }
    if (_gone) return;
    phase = Phase.listening;
    unawaited(ear.awake(true).catchError((_) {}));
    _mic = ear.sound().listen(_take, onError: (Object e) {
      debugPrint('mic: $e');
      if (_used > rate * 3) {
        finish(); // the microphone was taken away (a call): mark what was said
      } else {
        _fail('mic');
      }
    });
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      seconds.value++;
      if (seconds.value == 7 && _peak < 0.004) {
        tooQuiet = true;
        notifyListeners();
      }
      if (seconds.value >= longest.inSeconds) finish();
    });
    notifyListeners();
  }

  void _fail(String why) {
    if (_gone) return;
    _release();
    error = why;
    phase = Phase.failed;
    notifyListeners();
  }

  void _take(Float32List pcm) {
    if (phase != Phase.listening) return;
    if (_used + pcm.length > _sound.length) {
      _sound = Float32List(_sound.length * 2)..setRange(0, _used, _sound);
    }
    _sound.setRange(_used, _used + pcm.length, pcm);
    _used += pcm.length;
    final v = loudness(pcm, 0, pcm.length);
    level.value = math.min(1, v * 9);
    if (v > _peak) {
      _peak = v;
      if (tooQuiet && v >= 0.004) {
        tooQuiet = false;
        notifyListeners();
      }
    }
    unawaited(_pump());
  }

  Future<void> _pump() async {
    if (_busy || _gone || phase != Phase.listening || _used - _seen < rate * 1.2) return;
    _busy = true;
    try {
      while (!_gone && phase == Phase.listening && _used - _seen >= rate * 1.2) {
        _seen = _used;
        await _listener.step(_sound, _used);
        if (_gone || phase != Phase.listening) break;
        _follow([for (final w in _listener.kept) w.text, for (final w in _listener.pending) w.text]);
      }
    } catch (e) {
      debugPrint('listen: $e');
      _busy = false;
      return _fail('engine');
    }
    _busy = false;
    if (phase == Phase.checking) unawaited(_close());
  }

  void _follow(List<String> words) {
    _skipped = openingLength(words, basmala: _basmalaIsVerse);
    heard = words.sublist(_skipped);
    final j = judge(text.passage, heard);
    judged = j;
    var far = -1;
    for (var i = 0; i < j.state.length; i++) {
      final m = j.state[i];
      if (m != Mark.none) far = i;
      // a mistake is shown only once the reciter has moved on
      live[i].value = m.good || (m.off && i < j.last - 3) ? m : Mark.none;
    }
    if (far > reached.value) reached.value = far;
  }

  /// Shows him the next hidden word.
  void hint() {
    if (phase != Phase.listening) return;
    final from = judged?.last ?? 0;
    for (var i = from; i < text.length; i++) {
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
    _release();
    notifyListeners();
    if (!_busy) unawaited(_close());
  }

  bool _closing = false;
  Future<void> _close() async {
    if (_closing || _gone) return;
    _closing = true;
    try {
      await _listener.step(_sound, _used, last: true);
      final said = _listener.kept;
      final words = [for (final w in said) w.text];
      _skipped = openingLength(words, basmala: _basmalaIsVerse);
      heard = words.sublist(_skipped);
      final j = judge(text.passage, heard), total = _used / rate;
      // before marking anything, hear the doubtful places once more
      final at = [for (final w in said.skip(_skipped)) Span(w.from, w.to)];
      for (final d in doubts(j, at, total).take(20)) {
        if (_gone) return;
        cleared += settle(j, text.passage, d, await _listener.again(_sound, _used, d.from, d.to));
      }
      judged = j;
    } catch (e) {
      debugPrint('check: $e');
      return _fail('engine');
    }
    if (_gone) return;
    _sound = Float32List(0); // the voice is gone the moment it is no longer needed
    phase = Phase.done;
    notifyListeners();
  }

  void _release() {
    _mic?.cancel();
    _mic = null;
    _clock?.cancel();
    level.value = 0;
    unawaited(ear.awake(false).catchError((_) {}));
  }

  @override
  void dispose() {
    _gone = true;
    _release();
    super.dispose();
  }
}
