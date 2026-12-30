import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/ear/match.dart';
import 'package:hifz/quran/quran.dart';
import 'package:hifz/state/recital.dart';

import 'fake_ear.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final q = readQuran();

  Future<Recital> recite(Range range, List<String> Function(RangeText t) words, {void Function(Recital r)? midway}) async {
    final ear = FakeEar(), t = RangeText(q, range), r = Recital(ear: ear, modelPath: 'x', vocab: ear.vocab, text: t);
    await r.start();
    expect(ear.screenOn, isTrue);
    final all = ear.pieces(ear.voice(words(t))).toList();
    for (final (i, p) in all.indexed) {
      ear.send(p);
      await Future<void>.delayed(Duration.zero);
      if (i == all.length ~/ 2) midway?.call(r);
    }
    r.finish();
    for (var i = 0; i < 200 && r.phase != Phase.done; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(r.phase, Phase.done);
    expect(ear.screenOn, isFalse);
    return r;
  }

  test('a right recitation is all right, whatever is said before it', () async {
    for (final range in const [Range(1, 1, 7), Range(67, 1, 10), Range(2, 255, 257), Range(36, 1, 30)]) {
      final r = await recite(range, (t) => ['أعوذ', 'بالله', 'من', 'الشيطان', 'الرجيم', '|', if (range.s != 1) ...['بسم', 'الله', 'الرحمن', 'الرحيم', '|'], ...sayings(t)]);
      expect(r.judged!.state.every((m) => m.good), isTrue, reason: '${range.code} ${r.judged!.state}');
    }
  });

  test('skipped, changed and repeated words', () async {
    final r = await recite(const Range(67, 1, 5), (t) {
      final w = sayings(t, skip: {10, 11}, change: {20: 'محمد'});
      return [...w.take(8), ...w.take(8), ...w.skip(8)]; // went back once
    });
    final s = r.judged!.state;
    expect([s[10], s[11]], [Mark.miss, Mark.miss]);
    expect(s[20], Mark.bad);
    expect([for (var i = 0; i < s.length; i++) if (s[i].off) i], [10, 11, 20]);
  });

  test('stopping early leaves the rest open; hints are remembered', () async {
    final r = await recite(const Range(78, 1, 20), (t) => sayings(t, until: 12), midway: (r) => r.hint());
    final s = r.judged!.state;
    expect(s.take(12).every((m) => m.good), isTrue);
    expect(s.skip(12).every((m) => m == Mark.none), isTrue);
    expect(r.helped.length, 1);
  });

  test('silence, a lost microphone and a phone that cannot run the file', () async {
    final quiet = await recite(const Range(112, 1, 4), (t) => ['|', '|', '|', '|']);
    expect(quiet.judged!.state.every((m) => m == Mark.none), isTrue);

    final ear = FakeEar()..broken = true, t = RangeText(q, const Range(112, 1, 4));
    final bad = Recital(ear: ear, modelPath: 'x', vocab: ear.vocab, text: t);
    await bad.start();
    expect(bad.error, 'engine');

    final e2 = FakeEar(), lost = Recital(ear: e2, modelPath: 'x', vocab: e2.vocab, text: t);
    await lost.start();
    e2.cut('busy');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(lost.error, 'mic');
  });
}
