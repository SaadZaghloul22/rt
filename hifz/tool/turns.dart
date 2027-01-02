// Part of the emulator test (tool/check_main.dart): how long it takes to get from one sura to another, on the real screens with the real engine.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:hifz/ear/ear.dart';
import 'package:hifz/main.dart';
import 'package:hifz/quran/quran.dart';
import 'package:hifz/screens/range_sheet.dart';
import 'package:hifz/screens/start.dart';
import 'package:hifz/state/app_state.dart';
import 'package:hifz/state/memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Silence, until there is a [voice] to play.
class StageEar extends PhoneEar {
  Float32List? voice;
  int _at = 0;
  void Function()? onSound;
  void play(Float32List v) {
    _at = 0;
    voice = v;
  }

  @override
  Stream<Float32List> sound() {
    onSound?.call();
    return Stream.periodic(const Duration(milliseconds: 100), (_) {
      final v = voice;
      if (v == null || _at + 1600 > v.length) return Float32List(1600);
      _at += 1600;
      return Float32List.fromList(v.sublist(_at - 1600, _at));
    });
  }
}

Element? _find(Key k) {
  Element? out;
  void go(Element e) {
    if (out != null) return;
    if (e.widget.key == k) {
      out = e;
      return;
    }
    e.visitChildren(go);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(go);
  return out;
}

Future<void> turns(Quran quran, List<String> vocab, Float32List voice, void Function(String line) tell) async {
  final ear = StageEar(), app = AppState(prefs: await SharedPreferences.getInstance(), quran: quran, memory: Memory(), ear: ear, vocab: vocab, defaultLang: 'ar');
  runApp(RecallRoot(app: app, checkUpdates: false));
  Future<void> rest(int ms) => Future<void>.delayed(Duration(milliseconds: ms));
  await rest(2500);
  final frames = <FrameTiming>[];
  SchedulerBinding.instance.addTimingsCallback(frames.addAll);
  String name() => (_find(const Key('passage-name'))?.widget as Text?)?.data ?? '';

  /// [shown]: from the touch until the new sura stands there. [ready]: until the microphone listens. [longest]: the longest single frame.
  Future<String> press(String key, {bool recital = true}) async {
    await rest(1300);
    frames.clear();
    final was = name(), c = Stopwatch()..start();
    int? ready;
    ear.onSound = () => ready = c.elapsedMilliseconds;
    final go = (_find(Key(key))!.widget as IconButton).onPressed;
    if (go == null) return 'busy';
    go();
    await SchedulerBinding.instance.endOfFrame;
    while (recital && name() == was && c.elapsed.inSeconds < 90) {
      await rest(4);
      await SchedulerBinding.instance.endOfFrame;
    }
    final shown = c.elapsedMilliseconds;
    while (recital && ready == null && c.elapsed.inSeconds < 90) {
      await rest(10);
    }
    await rest(1600); // frame times come once a second
    final longest = frames.fold(0, (a, f) => math.max(a, f.buildDuration.inMilliseconds)), slow = frames.where((f) => f.buildDuration.inMilliseconds > 16).length;
    return 'shown=$shown ready=${ready ?? '-'} longest=$longest slow=$slow';
  }

  Future<void> group(String title, String key, int n, {bool recital = true}) async {
    for (var i = 1; i <= n; i++) {
      tell('turn $title.$i ${await press(key, recital: recital)}');
    }
  }

  BuildContext at() => _find(const Key('lead'))!;
  void leave() => Navigator.of(_find(const Key('passage-name')) ?? _find(const Key('sheet-go')) ?? at()).pop();

  for (final s in [2, 77]) {
    unawaited(showRange(at(), app.stretch(s, 1)));
    await rest(1500);
    await group('sheet$s', 'sheet-next_sura', 3, recital: false);
    leave();
    await rest(1200);
  }
  // nothing said yet
  for (final (title, r) in [('long', Range(67, 1, quran.sura(67).count)), ('short', Range(105, 1, quran.sura(105).count)), ('huge', const Range(1, 1, 7)), ('part', app.stretch(2, 1))]) {
    unawaited(startRecital(at(), r));
    await rest(2500);
    await group(title, 'next_sura', 3);
    leave();
    await rest(1500);
  }
  // after he has recited: a part, the whole, and with a verse left out
  for (final (title, v) in [
    ('said12s', voice.sublist(0, 12 * 16000)),
    ('said', voice),
    ('slipped', Float32List.fromList([...voice.sublist(0, (15.6 * 16000).round()), ...voice.sublist((20.2 * 16000).round())])),
  ]) {
    ear.voice = null;
    unawaited(startRecital(at(), const Range(1, 1, 7)));
    await rest(2500);
    ear.play(v);
    await rest(v.length ~/ 16 + 1000);
    final n = app.memory.sessions.length;
    ear.voice = null;
    await group(title, 'next_sura', 1);
    for (var i = 0; i < 600 && app.memory.sessions.length == n; i++) {
      await rest(100);
    }
    final s = app.memory.sessions;
    tell('turn $title saved=${s.length - n} good=${s.isEmpty ? '-' : '${s.last.good}/${s.last.said}'}');
    leave();
    await rest(1500);
  }
  SchedulerBinding.instance.removeTimingsCallback(frames.addAll);
  ear.onSound = null;
}
