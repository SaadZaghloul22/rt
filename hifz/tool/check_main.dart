// Not part of the app: a start file for the emulator test. It uses the app's own code in a release build:
// opens the speech engine from the app package with the phone in flight mode, hears a recorded Fatiha (right, then with a verse cut out),
// times how soon the words appear,
// opens the real microphone, and sets the reminder. Everything it finds is printed for tool/emulator_run.sh.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:hifz/ear/ear.dart';
import 'package:hifz/ear/finder.dart';
import 'package:hifz/ear/hearing.dart';
import 'package:hifz/ear/match.dart';
import 'package:hifz/main.dart';
import 'package:hifz/quran/quran.dart';
import 'package:hifz/services/reminder.dart';
import 'package:hifz/state/drill.dart';
import 'package:hifz/state/recital.dart';
import 'package:path_provider/path_provider.dart';

import 'turns.dart';


class RecordedEar extends PhoneEar {
  RecordedEar(this.voice, {this.fast = 1});
  final Float32List voice;
  final int fast; // so many times faster than it was said
  @override
  Stream<Float32List> sound() => Stream.periodic(Duration(milliseconds: 100 ~/ fast), (i) => i).takeWhile((i) => (i + 1) * 1600 <= voice.length).map((i) => Float32List.fromList(voice.sublist(i * 1600, (i + 1) * 1600)));
}

Future<Float32List> _voice([String name = 'fatiha']) async {
  final f = File('${(await getExternalStorageDirectory())!.path}/$name.wav');
  for (var i = 0; i < 60 && !await f.exists(); i++) {
    await Future<void>.delayed(const Duration(seconds: 1)); // tool/emulator_run.sh puts it there
  }
  await Future<void>.delayed(const Duration(seconds: 2));
  final d = ByteData.sublistView(await f.readAsBytes());
  var at = 12, format = 0;
  while (at + 8 <= d.lengthInBytes) {
    final id = String.fromCharCodes([for (var i = 0; i < 4; i++) d.getUint8(at + i)]), n = d.getUint32(at + 4, Endian.little);
    if (id == 'fmt ') format = d.getUint16(at + 8, Endian.little);
    if (id == 'data') {
      if (format == 3) return Float32List.fromList([for (var i = at + 8; i + 4 <= at + 8 + n && i + 4 <= d.lengthInBytes; i += 4) d.getFloat32(i, Endian.little)]);
      return Float32List.fromList([for (var i = at + 8; i + 2 <= at + 8 + n && i + 2 <= d.lengthInBytes; i += 2) d.getInt16(i, Endian.little) / 32768]);
    }
    at += 8 + n + (n & 1);
  }
  throw Exception('wav');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(home: Scaffold(body: Center(child: Text('check')))));
  Future<void> step(String name, Future<String> Function() job) async {
    try {
      debugPrint('CHECK $name ${await job()}');
    } catch (e, s) {
      debugPrint('CHECK $name error $e ${'$s'.split('\n').take(3).join(' / ')}');
    }
  }

  final quran = await Quran.load(), vocab = await loadVocab();
  late Float32List voice;
  await step('net', () async {
    try {
      await Socket.connect('1.1.1.1', 443, timeout: const Duration(seconds: 5));
      return 'there';
    } catch (e) {
      return 'none';
    }
  });
  await step('open', () async {
    final c = Stopwatch()..start();
    await PhoneEar().open();
    return 'true in ${c.elapsedMilliseconds}ms';
  });
  await step('voice', () async => '${(voice = await _voice()).length ~/ 16000}s');
  await step('turns', () async {
    await turns(quran, vocab, voice, (l) => debugPrint('CHECK $l'));
    return 'end';
  });
  Future<String> recite(Float32List v) async {
    final ear = RecordedEar(v), text = RangeText(quran, const Range(1, 1, 7));
    final told = <int>[];
    late final Recital r;
    r = Recital(ear: ear, vocab: vocab, text: text, onSlip: () => told.add(r.seconds.value));
    await r.start();
    if (r.phase == Phase.failed) return 'failed ${r.error}';
    await Future<void>.delayed(Duration(seconds: v.length ~/ 16000 + 3));
    final live = r.live.where((m) => m.value.good).length, c = Stopwatch()..start();
    r.finish();
    while (r.phase == Phase.checking && c.elapsed.inSeconds < 120) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final s = r.judged!.state;
    return 'alerts=${told.length} at=${told.join('/')} right=${s.where((m) => m.good).length} missed=${[for (var i = 0; i < s.length; i++) if (s[i].off) '$i:${s[i].name}'].join(',')} live=$live wait=${c.elapsed.inMilliseconds}ms delay=${r.delay?.toStringAsFixed(2)} delays=${(r.delays..sort()).map((d) => d.toStringAsFixed(1)).join('/')} threads=${ear.threads} speed=${(ear.speed / 1000).toStringAsFixed(3)} heard=${r.heard.join(' ')}';
  }

  await step('right', () => recite(voice));
  // without «مالك يوم الدين»
  await step('cut', () => recite(Float32List.fromList([...voice.sublist(0, (15.6 * 16000).round()), ...voice.sublist((20.2 * 16000).round())])));
  await PhoneEar().open(renew: true);
  await step('again', () => recite(Float32List.fromList(voice.sublist(0, 20 * 16000)))); // now with the faster of the two engine settings
  // a whole long sura, recited by a real reciter: longer than the window it is followed through, and than the sound that is kept
  await step('long', () async {
    final v = await _voice('long'), text = RangeText(quran, const Range(19, 1, 98)), told = <int>[], ear = RecordedEar(v, fast: 4), c = Stopwatch()..start();
    late final Recital r;
    r = Recital(ear: ear, vocab: vocab, text: text, onSlip: () => told.add(r.reached.value));
    await r.start();
    await Future<void>.delayed(Duration(seconds: v.length ~/ 64000 + 15));
    final at = r.reached.value;
    r.finish();
    while (r.phase == Phase.checking && c.elapsed.inMinutes < 12) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final s = r.judged!.state;
    return 'minutes=${v.length ~/ 960000} words=${s.length} reached=${at + 1} good=${s.where((m) => m.good).length} none=${s.where((m) => m == Mark.none).length} off=${[for (var i = 0; i < s.length; i++) if (s[i].off) '$i:${s[i].name}:${text.spots[i].word.plain}'].join(',')} told=${told.join('/')} extra=${r.judged!.extra} speed=${(ear.speed / 1000).toStringAsFixed(3)}';
  });
  await step('find', () async {
    final c = Stopwatch()..start(), f = await Finder.build(quran), ready = c.elapsedMilliseconds, got = Completer<String>();
    late final Hearing h;
    h = Hearing(RecordedEar(voice), vocab, onFail: (w) => got.complete('failed $w'), onWords: (_) async {
      final all = [for (final w in h.said) w.text];
      if (all.length > h.kept.length) all.removeLast();
      final words = all.sublist(openingLength(all, basmala: false)), found = f.find(words);
      if (words.length >= 4 && Finder.sure(found, words.length) && !got.isCompleted) got.complete('at=${found.first.s}:${found.first.ayah} after=${h.total.toStringAsFixed(1)}s words=${words.length}');
    });
    await h.start();
    final r = await got.future.timeout(const Duration(seconds: 60), onTimeout: () => 'nothing');
    h.dispose();
    return '$r index=${ready}ms';
  });
  await step('drill', () async {
    final text = RangeText(quran, const Range(1, 1, 7)), ear = RecordedEar(Float32List.fromList([...voice, ...Float32List(16000 * 2)])), moves = <String>[];
    final d = Drill(ear: ear, vocab: vocab, text: text);
    d.addListener(() => moves.add('${d.piece}.${d.rung.name}.${d.done}:${d.went}'));
    await d.start(); // the first piece is read once, then he goes on: it must count once
    await Future<void>.delayed(const Duration(seconds: 14));
    d.dispose();
    return 'done=${d.done} went=${d.went} moves=${moves.join(',')}';
  });
  await step('alert', () async {
    await PhoneEar().alert(sound: true);
    await Future<void>.delayed(const Duration(seconds: 1));
    await PhoneEar().alert(sound: false);
    return 'given';
  });
  await step('mic', () async {
    final ear = PhoneEar(), n = await ear.sound().timeout(const Duration(seconds: 10)).take(8).length;
    return 'pieces=$n allowed=${await ear.allowed()}';
  });
  await step('pause', () async {
    final h = Hearing(PhoneEar(), vocab, onWords: (_) async {}, onFail: (w) => debugPrint('CHECK pause failed $w'));
    Future<double> after(int ms) async {
      await Future<void>.delayed(Duration(milliseconds: ms));
      return h.total;
    }

    unawaited(h.start());
    final a = await after(3000);
    h.pause();
    final b = await after(2500);
    h.resume();
    final c = await after(3000);
    h.pause();
    h.resume(); // at once: the phone must give the microphone back in time
    final d = await after(3000);
    h.dispose();
    final ok = a > 1.5 && b - a < 1.6 && c - b > 1.5 && d - c > 2.5;
    return '${ok ? 'right' : 'wrong'} ${[a, b, c, d].map((x) => x.toStringAsFixed(1)).join(' ')}';
  });
  await step('reminder', () async => 'set=${await Reminder.enable(9, 0, (_) => (title: 'check', body: 'check'), 'check')}');
  debugPrint('CHECK end');
}
