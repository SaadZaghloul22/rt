// Not part of the app: a start file for the emulator test. It uses the app's own code in a release build:
// downloads the listening file from the real address, hears a recorded Fatiha (right, then with a verse cut out),
// opens the real microphone, and sets the reminder. Everything it finds is printed for tool/emulator_run.sh.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:hifz/ear/ear.dart';
import 'package:hifz/ear/match.dart';
import 'package:hifz/ear/model_store.dart';
import 'package:hifz/main.dart';
import 'package:hifz/quran/quran.dart';
import 'package:hifz/services/reminder.dart';
import 'package:hifz/state/recital.dart';
import 'package:path_provider/path_provider.dart';

const _wav = 'https://raw.githubusercontent.com/lonely-v3n1x/quran-asr/HEAD/tests/data/fatiha.wav';

class RecordedEar extends PhoneEar {
  RecordedEar(this.voice);
  final Float32List voice;
  @override
  Stream<Float32List> sound() => Stream.periodic(const Duration(milliseconds: 250), (i) => i).takeWhile((i) => (i + 1) * 4000 <= voice.length).map((i) => Float32List.fromList(voice.sublist(i * 4000, (i + 1) * 4000)));
}

Future<Float32List> _voice() async {
  final r = await (await HttpClient().getUrl(Uri.parse(_wav))).close(), b = BytesBuilder();
  await r.forEach(b.add);
  final d = ByteData.sublistView(b.toBytes());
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

  final dir = await getApplicationSupportDirectory(), model = ModelStore(dir), quran = await Quran.load(), vocab = await loadVocab();
  late Float32List voice;
  await step('file', () async {
    final c = Stopwatch()..start();
    await model.look();
    final ok = await model.fetch();
    return '$ok ${model.problem ?? ''} in ${c.elapsed.inSeconds}s size ${await model.file.length()}';
  });
  await step('voice', () async => '${(voice = await _voice()).length ~/ 16000}s');
  Future<String> recite(Float32List v) async {
    final ear = RecordedEar(v), text = RangeText(quran, const Range(1, 1, 7));
    final r = Recital(ear: ear, modelPath: model.file.path, vocab: vocab, text: text);
    await r.start();
    if (r.phase == Phase.failed) return 'failed ${r.error}';
    await Future<void>.delayed(Duration(seconds: v.length ~/ 16000 + 3));
    final live = r.live.where((m) => m.value.good).length, c = Stopwatch()..start();
    r.finish();
    while (r.phase == Phase.checking && c.elapsed.inSeconds < 120) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final s = r.judged!.state;
    return 'right=${s.where((m) => m.good).length} missed=${[for (var i = 0; i < s.length; i++) if (s[i].off) '$i:${s[i].name}'].join(',')} live=$live wait=${c.elapsed.inMilliseconds}ms speed=${(ear.speed / 1000).toStringAsFixed(3)} heard=${r.heard.join(' ')}';
  }

  await step('right', () => recite(voice));
  // without «مالك يوم الدين»
  await step('cut', () => recite(Float32List.fromList([...voice.sublist(0, (15.6 * 16000).round()), ...voice.sublist((20.2 * 16000).round())])));
  await step('mic', () async {
    final ear = PhoneEar(), n = await ear.sound().timeout(const Duration(seconds: 10)).take(8).length;
    return 'pieces=$n allowed=${await ear.allowed()}';
  });
  await step('reminder', () async => 'set=${await Reminder.enable(9, 0, (_) => (title: 'check', body: 'check'), 'check')}');
  debugPrint('CHECK end');
}
