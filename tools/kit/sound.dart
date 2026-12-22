// Shared sound effects (copied into the apps that need them as lib/kit/sound.dart).
//
// Every sound is a short WAV made by the app's own tool/sounds.py. Nothing plays until
// Sfx.init() runs, so tests stay silent, and a missing audio device never breaks a screen.
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class Sfx {
  Sfx._();

  static bool _ready = false;
  static final muted = ValueNotifier<bool>(false);
  static final _pool = <String, List<AudioPlayer>>{};
  static final _next = <String, int>{};
  static final _loops = <String, AudioPlayer>{};
  static final _starting = <String>{};

  static Future<void> init() async {
    try {
      await AudioPlayer.global.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
      _ready = true;
    } catch (e) {
      debugPrint('sound: $e');
    }
  }

  /// Plays assets/sounds/[name].wav once. The same sound may overlap itself up to three times.
  static Future<void> play(String name, {double volume = 1, double rate = 1}) async {
    if (!_ready || muted.value) return;
    try {
      final players = _pool.putIfAbsent(name, () => []);
      if (players.length < 3) players.add(AudioPlayer());
      final i = (_next[name] ?? 0) % players.length;
      _next[name] = i + 1;
      final p = players[i];
      await p.stop();
      await p.play(AssetSource('sounds/$name.wav'), volume: volume, mode: PlayerMode.lowLatency);
      if (rate != 1) await p.setPlaybackRate(rate.clamp(.5, 2));
    } catch (e) {
      debugPrint('play $name: $e');
    }
  }

  /// Keeps [name] looping with the given pitch and volume; call again to change them.
  static Future<void> loop(String name, {double volume = 1, double rate = 1}) async {
    if (!_ready || muted.value) return stopLoop(name);
    if (_starting.contains(name)) return;
    try {
      var p = _loops[name];
      if (p == null) {
        _starting.add(name);
        p = AudioPlayer();
        await p.setReleaseMode(ReleaseMode.loop);
        await p.play(AssetSource('sounds/$name.wav'), volume: volume, mode: PlayerMode.lowLatency);
        _loops[name] = p;
      }
      await p.setVolume(volume);
      await p.setPlaybackRate(rate.clamp(.5, 2));
    } catch (e) {
      debugPrint('loop $name: $e');
    } finally {
      _starting.remove(name);
    }
  }

  static Future<void> stopLoop(String name) async {
    final p = _loops.remove(name);
    if (p == null) return;
    try {
      await p.stop();
      await p.dispose();
    } catch (e) {
      debugPrint('stop $name: $e');
    }
  }

  static Future<void> stopAll() async {
    for (final name in _loops.keys.toList()) {
      await stopLoop(name);
    }
  }
}
