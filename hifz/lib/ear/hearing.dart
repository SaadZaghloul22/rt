import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'ear.dart';
import 'listener.dart';

/// The microphone and the speech engine working together: sound comes in, words come out, and [onWords] is told after every listen.
/// Reciting, the test, the repetition and finding a verse all hear through this.
class Hearing {
  Hearing(this._ear, this._vocab, {required this.onWords, required this.onFail, this.onTick, this.onQuiet});

  final Ear _ear;
  final List<String> _vocab;

  /// After every listen; the next one waits for it. [whole]: everything since the last breath was heard, not only the last seconds.
  final Future<void> Function(bool whole) onWords;
  final void Function(String why) onFail; // 'engine' or 'mic'
  final void Function(int seconds)? onTick;
  final VoidCallback? onQuiet;

  final level = ValueNotifier(0.0);
  final seconds = ValueNotifier(0);
  bool tooQuiet = false;

  late Listener _listener = Listener(_ear.hear, _vocab);
  Float32List _sound = Float32List(rate * 60);
  int _used = 0, _at = 0;
  double _peak = 0, _cost = 0;
  bool _on = false, _open = false, _busy = false, _gone = false, _rests = false;
  Completer<void>? _idle;
  StreamSubscription<Float32List>? _mic;
  Timer? _clock;

  /// Seconds of sound since the start, or since [restart].
  double get total => (_listener.gone + _used) / rate;
  List<Heard> get kept => _listener.kept;
  List<Heard> get said => [..._listener.kept, ..._listener.pending];

  /// How long he has been quiet.
  double get silence => _listener.silence();

  /// Seconds since the last word, or since he went on after a pause.
  double get idle => total - math.max(_since, said.isEmpty ? 0 : said.last.to);
  double _since = 0;

  /// The microphone listens at once; the engine may still be busy or loading, and then catches up. Done when the engine is there.
  Future<void> start() async {
    _on = true;
    _listen();
    try {
      await _ear.open();
    } catch (e) {
      debugPrint('engine: $e');
      if (!_gone) onFail('engine');
      return;
    }
    _open = true;
    unawaited(_pump());
  }

  void _listen() {
    unawaited(_ear.awake(true).catchError((_) {}));
    _mic = _ear.sound().listen(_take, onError: (Object e) {
      debugPrint('mic: $e');
      if (_on) onFail('mic');
    });
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      seconds.value++;
      if (seconds.value == 7 && _peak < 0.004) {
        tooQuiet = true;
        onQuiet?.call();
      }
      onTick?.call(seconds.value);
    });
  }

  void _quiet() {
    _mic?.cancel();
    _mic = null;
    _clock?.cancel();
    _clock = null;
    level.value = 0;
    unawaited(_ear.awake(false).catchError((_) {}));
  }

  /// Closes the microphone for a while. What was said until now is still heard, and [resume] goes on from there.
  void pause() {
    if (!_on || _rests) return;
    _rests = true;
    _quiet();
    _take(Float32List(rate)); // a breath: the words before it are finished
  }

  void resume() {
    if (!_on || !_rests) return;
    _rests = false;
    _since = total;
    _listen();
  }

  void _take(Float32List pcm) {
    if (!_on) return;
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
        onQuiet?.call();
      }
    }
    unawaited(_pump());
  }

  /// How much new sound the next listen waits for: a little longer than the last one took, so the phone rests in between.
  int get _wait => (rate * math.max(0.35, _cost * 1.15)).round();

  bool get _much => _rests ? _used > _at : _used - _at >= _wait;

  Future<void> _pump() async {
    if (_busy || !_open || !_on || !_much) return;
    _busy = true;
    var ok = true;
    try {
      while (_on && _much) {
        _at = _used;
        final c = Stopwatch()..start(), whole = _listener.due(_sound, _used);
        whole ? await _listener.step(_sound, _used) : await _listener.glance(_sound, _used);
        _cost = c.elapsedMicroseconds / 1e6;
        if (!_on) break;
        await onWords(whole);
        _shorten();
      }
    } catch (e) {
      debugPrint('listen: $e');
      ok = false;
    }
    _busy = false;
    _idle?.complete();
    _idle = null;
    if (!ok && !_gone) onFail('engine');
  }

  /// A long recitation would fill the phone's memory: of more than eight minutes only the last five are kept.
  void _shorten() {
    if (_used < 470 * rate) return;
    final a = (_used - 300 * rate) ~/ 800 * 800;
    _sound.setRange(0, _used - a, _sound, a);
    _used -= a;
    _at -= a;
    _listener.gone += a;
  }

  /// Hears one stretch again.
  Future<List<String>> again(double from, double to) => _listener.again(_sound, _used, from, to);

  /// Starts over from this second; the microphone stays open. Only from inside [onWords].
  void restart(double from) {
    final a = ((from * rate).round() - _listener.gone).clamp(0, _used);
    _sound.setRange(0, _used - a, _sound, a);
    _used -= a;
    _at = 0;
    _listener = Listener(_ear.hear, _vocab);
  }

  /// Closes the microphone.
  void stop() {
    if (!_on) return;
    _on = false;
    _quiet();
  }

  /// After [stop]: hears what is left. Then [kept] holds every word.
  Future<void> last() async {
    if (_busy) await (_idle ??= Completer<void>()).future;
    if (!_gone) await _listener.step(_sound, _used, last: true);
  }

  /// The voice is gone the moment it is no longer needed.
  void forget() {
    _sound = Float32List(0);
    _used = 0;
  }

  void dispose() {
    _gone = true;
    stop();
  }
}
