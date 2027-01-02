import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/ear/match.dart';
import 'package:hifz/quran/quran.dart';
import 'package:hifz/state/recital.dart';

import 'fake_ear.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final q = readQuran();

  Future<Recital> recite(Range range, List<String> Function(RangeText t) words, {void Function(Recital r)? midway, void Function()? onSlip}) async {
    final ear = FakeEar(), t = RangeText(q, range), r = Recital(ear: ear, vocab: ear.vocab, text: t, onSlip: onSlip);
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

  test('a slip is told once, a right recitation never', () async {
    for (final (skip, change, want) in [(<int>{}, <int, String>{}, 0), ({10, 11}, <int, String>{}, 1), ({6}, {24: 'محمد'}, 2)]) {
      final ear = FakeEar(), t = RangeText(q, const Range(67, 1, 5));
      var n = 0;
      final r = Recital(ear: ear, vocab: ear.vocab, text: t, onSlip: () => n++);
      await r.start();
      for (final p in ear.pieces(ear.voice(sayings(t, skip: skip, change: change)))) {
        ear.send(p);
        await Future<void>.delayed(Duration.zero);
      }
      expect(n, want);
      expect(r.told, {...skip, ...change.keys});
      r.finish();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(r.mended, isEmpty);
    }
  });

  test('a question: the words shown are not judged, said or not', () async {
    for (final from in const [0, 2, 4]) {
      final ear = FakeEar(), t = RangeText(q, const Range(67, 6, 8), most: 24), r = Recital(ear: ear, vocab: ear.vocab, text: t, given: 4, endsItself: true);
      await r.start();
      for (final p in ear.pieces(ear.voice([for (var i = from; i < t.length; i++) t.passage.forms[i].last, '|', '|']))) {
        ear.send(p);
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      for (var i = 0; i < 100 && r.phase != Phase.done; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(r.phase, Phase.done, reason: 'it ends by itself');
      expect(r.judged!.state.skip(4).every((m) => m.good), isTrue, reason: '$from ${r.judged!.state}');
      expect(r.judged!.state.take(4).any((m) => m.off), isFalse);
    }
  });

  test('stopping early leaves the rest open; hints are remembered', () async {
    final r = await recite(const Range(78, 1, 20), (t) => sayings(t, until: 12), midway: (r) => r.hint());
    final s = r.judged!.state;
    expect(s.take(12).every((m) => m.good), isTrue);
    expect(s.skip(12).every((m) => m == Mark.none), isTrue);
    expect(r.helped.length, 1);
  });

  test('words appear soon after they are said, and never before', () async {
    final ear = FakeEar(), t = RangeText(q, const Range(67, 1, 5)), r = Recital(ear: ear, vocab: ear.vocab, text: t);
    await r.start();
    final pieces = ear.pieces(ear.voice(sayings(t))).toList();
    var sent = 0;
    for (final p in pieces) {
      ear.send(p);
      sent++;
      await Future<void>.delayed(Duration.zero);
      final shown = r.live.where((m) => m.value.good).length, second = sent * .25;
      // .5 s a word, .6 s a breath after every fifth, .4 s before the first
      var said = 0;
      for (var at = .4; said < t.length && at + .02 < second; said++) {
        at += .5 + (said % 5 == 4 ? .6 : 0);
      }
      expect(shown, lessThanOrEqualTo(said), reason: 'at $second');
    }
    expect(r.live.where((m) => m.value.good).length, greaterThan(t.length - 3));
    expect(r.delay, lessThan(.7));
    r.finish();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(r.judged!.state.every((m) => m.good), isTrue);
  });

  test('a silence in the middle does not stop it', () async {
    final r = await recite(const Range(67, 1, 5), (t) {
      final w = sayings(t);
      return [...w.take(20), for (var i = 0; i < 20; i++) '|', ...w.skip(20)];
    });
    expect(r.judged!.state.every((m) => m.good), isTrue);
  });

  test('a whole long sura is followed to the end, with the same marks as a short one', () async {
    // more than twice the window, and more sound than the phone keeps
    const range = Range(2, 1, 82);
    final skip = {40, 333, 334, 335, 700, 1100}, change = {150: 'محمد', 520: 'محمد', 901: 'محمد'};
    var n = 0;
    late RangeText t;
    final r = await recite(range, (x) {
      t = x;
      final w = <String>[];
      for (var i = 0; i < x.length - 40; i++) {
        if (!skip.contains(i)) w.add(change[i] ?? x.passage.forms[i].last);
        if (i % 5 == 4) w.add('|');
        if (i == 640) w.addAll([for (var k = 600; k <= 640; k++) x.passage.forms[k].last, '|']); // goes back two verses
      }
      return w;
    }, onSlip: () => n++);
    expect(t.length, greaterThan(1100));
    final s = r.judged!.state;
    expect(s.length, t.length);
    expect({for (var i = 0; i < s.length; i++) if (s[i].off) i}, {...skip, ...change.keys});
    expect([for (var i = 0; i < t.length - 40; i++) if (s[i] == Mark.none) i], isEmpty);
    expect(s.skip(t.length - 40).every((m) => m == Mark.none), isTrue);
    expect(r.reached.value, t.length - 41);
    expect(n, 7, reason: 'each slip is told once');
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('after a pause he goes on from where he stopped, or a little before', () async {
    for (final back in const [0, 6]) {
      final ear = FakeEar(), t = RangeText(q, const Range(67, 1, 8)), r = Recital(ear: ear, vocab: ear.vocab, text: t);
      Future<void> say(List<String> words) async {
        for (final p in ear.pieces(ear.voice(words))) {
          ear.send(p);
          await Future<void>.delayed(Duration.zero);
        }
      }

      await r.start();
      await say(sayings(t, until: 30));
      r.pause();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(r.resting, isTrue);
      expect(ear.screenOn, isFalse);
      expect([for (var i = 0; i < 30; i++) r.live[i].value.good], everyElement(isTrue), reason: 'all he said is there at once');
      await say(['محمد', 'محمد', 'محمد']); // the microphone is closed
      r.resume();
      expect(ear.screenOn, isTrue);
      await say([for (var i = 30 - back; i < t.length; i++) ...[t.passage.forms[i].last, if (i % 5 == 4) '|']]);
      r.finish();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(r.judged!.state.every((m) => m.good), isTrue, reason: '$back ${r.judged!.state}');
      expect(r.judged!.extra, 0);
      expect(r.told, isEmpty);
    }
  });

  test('when the microphone is taken away in the middle it waits for him', () async {
    final ear = FakeEar(), t = RangeText(q, const Range(67, 1, 5)), r = Recital(ear: ear, vocab: ear.vocab, text: t);
    await r.start();
    for (final p in ear.pieces(ear.voice(sayings(t, until: 15)))) {
      ear.send(p);
      await Future<void>.delayed(Duration.zero);
    }
    ear.cut('lost');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(r.phase, Phase.listening);
    expect(r.resting, isTrue);
    r.finish(); // he may also leave it at that
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(r.judged!.state.where((m) => m.good).length, 15);
  });

  test('silence, a lost microphone and a phone that cannot run the file', () async {
    final quiet = await recite(const Range(112, 1, 4), (t) => ['|', '|', '|', '|']);
    expect(quiet.judged!.state.every((m) => m == Mark.none), isTrue);

    final ear = FakeEar()..broken = true, t = RangeText(q, const Range(112, 1, 4));
    final bad = Recital(ear: ear, vocab: ear.vocab, text: t);
    await bad.start();
    expect(bad.error, 'engine');

    final e2 = FakeEar(), lost = Recital(ear: e2, vocab: e2.vocab, text: t);
    await lost.start();
    e2.cut('busy');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(lost.error, 'mic');
  });
}
