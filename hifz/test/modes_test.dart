import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart' hide Finder;
import 'package:hifz/ear/finder.dart';
import 'package:hifz/ear/match.dart';
import 'package:hifz/quran/quran.dart';
import 'package:hifz/state/drill.dart';
import 'package:hifz/state/memory.dart';
import 'package:hifz/state/quiz.dart';
import 'package:hifz/state/recital.dart' show Phase;

import 'fake_ear.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final q = readQuran();
  late Finder f;
  setUpAll(() async => f = await Finder.build(q));

  test('finds real recitations anywhere in the Quran, and is never sure of a wrong place', () {
    expect(f.length, greaterThan(77000));
    final all = jsonDecode(File('test/fixtures.json').readAsStringSync()) as List, random = math.Random(3);
    for (final (n, first, sure) in const [(6, .93, .6), (8, .95, .7), (10, .96, .75)]) {
      var asked = 0, right = 0, certain = 0;
      for (final x in all) {
        var h = heardWords(x['heard'] as String);
        h = h.sublist(openingLength(h, basmala: x['s'] == 1));
        for (var k = 0; k < 3 && h.length > n; k++) {
          final at = random.nextInt(h.length - n), found = f.find(h.sublist(at, at + n));
          asked++;
          bool ok(Place p) => p.s == x['s'] && p.ayah >= (x['from'] as int) && p.ayah <= (x['to'] as int);
          if (found.isNotEmpty && ok(found.first)) right++;
          if (Finder.sure(found, n)) {
            certain++;
            expect(ok(found.first), isTrue, reason: '${h.sublist(at, at + n)}');
          }
        }
      }
      expect(right / asked, greaterThan(first), reason: '$n words');
      expect(certain / asked, greaterThan(sure), reason: '$n words');
    }
  });

  test('a stray word in front does not move the place', () {
    for (final w in ['قالوا', 'الحكيم', 'من', 'يعلمون']) {
      final found = f.find(heardWords('$w انا ارسلنا نوحا الي قومه ان انذر'));
      expect([found.first.s, found.first.ayah, found.first.index], [71, 1, 0], reason: w);
      expect(Finder.sure(found, 8), isTrue);
    }
  });

  test('a right answer is right in every question of the test', () {
    final quiz = Quiz(f, [for (final s in q.suras) Range(s.n, 1, s.count)], random: math.Random(5));
    var asked = 0;
    for (var a = quiz.next(); a != null; a = quiz.next()) {
      final t = a.text.passage, said = [for (final x in t.forms.skip(a.given)) x.last];
      final s = judge(t, said, given: a.given).state.skip(a.given);
      expect(s.every((m) => m.good), isTrue, reason: '${a.text.range.code} ${a.given} $s');
      asked++;
    }
    expect(asked, greaterThan(2000));
  });

  test('words that are in many places are not claimed', () {
    for (final t in ['فباي الاء ربكما تكذبان', 'ان الله علي كل شيء قدير', 'يا ايها الذين امنوا', 'ويل يومئذ للمكذبين']) {
      final found = f.find(heardWords(t));
      expect(found.length, greaterThan(1), reason: t);
      expect(Finder.sure(found, 4), isFalse, reason: t);
    }
    expect(f.find(const ['xyz', 'ظغطبق']), isEmpty);
  });

  test('every question can be only one place, and has something left to say', () {
    final quiz = Quiz(f, [for (final s in const [2, 18, 36, 55, 67, 78, 93, 112]) Range(s, 1, q.sura(s).count)], random: math.Random(1)), seen = <String>{};
    for (var i = 0; i < 120; i++) {
      final a = quiz.next()!, t = a.text, at = f.startOf(t.range.s, t.range.from);
      expect(f.places(at, a.given), 1);
      expect(a.given, inInclusiveRange(3, 8));
      expect(t.length - a.given, inInclusiveRange(Quiz.fewest, Quiz.most));
      expect(seen.add('${t.range.s}:${t.range.from}'), isTrue, reason: 'not asked twice');
    }
    final small = Quiz(f, const [Range(108, 1, 3)]);
    while (small.next() != null) {}
    expect(Quiz(f, const []).next(), isNull);
    // only what he holds is asked: nothing past the end of a held stretch
    final held = Quiz(f, const [Range(67, 3, 6), Range(67, 20, 21)]);
    for (Ask? a; (a = held.next()) != null;) {
      expect(a!.text.range.from >= 3 && a.text.range.to <= 6 || a.text.range.from >= 20 && a.text.range.to <= 21, isTrue);
    }
  });

  test('pieces cover the passage once, in order, and none is too long to hold', () {
    for (final sura in q.suras) {
      for (var a = 1; a <= sura.count; a += 7) {
        final t = RangeText(q, Range(sura.n, a, math.min(sura.count, a + 6))), p = pieces(t);
        expect(p.first.from, 0);
        expect(p.last.to, t.length);
        for (var i = 1; i < p.length; i++) {
          expect(p[i].from, p[i - 1].to);
        }
        expect(p.every((x) => x.length <= 26 && (x.length >= 4 || p.length == 1)), isTrue, reason: '${t.range.code} ${[for (final x in p) x.length]}');
      }
    }
    expect([for (final x in pieces(RangeText(q, const Range(112, 1, 4)))) (x.from, x.to)], [(0, 4), (4, 10), (10, 15)]);
  });

  test('repetition: each right time counts, a slip does not, two slips make it easier', () async {
    final ear = FakeEar(), t = RangeText(q, const Range(112, 1, 4));
    var slips = 0;
    final at = <int>[], d = Drill(ear: ear, vocab: ear.vocab, text: t, onSlip: () => slips++, onPiece: at.add);
    await d.start();
    expect(d.phase, Phase.listening);
    Future<void> say(Iterable<int> words, {double rest = 1}) async {
      for (final p in ear.pieces(ear.voice([for (final i in words) t.passage.forms[i].last, '|', '|']))) {
        ear.send(p);
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      await Future<void>.delayed(Duration(milliseconds: (rest * 1000).round()));
      for (final p in ear.pieces(ear.voice(const ['|']))) {
        ear.send(p); // the room stays quiet
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
    }

    const verse = [0, 1, 2, 3];
    for (var i = 0; i < 3; i++) {
      expect((d.rung, d.done), (Rung.read, i));
      expect(d.hidden(2), isFalse);
      await say(verse, rest: .6);
    }
    expect((d.rung, d.done), (Rung.some, 0));
    expect([for (final i in verse) d.hidden(i)], [false, false, true, false]);
    d.show();
    await say(verse, rest: .6);
    expect((d.rung, d.done), (Rung.some, 0), reason: 'the words were on the screen');
    await say([0, 2, 3], rest: 2);
    expect((slips, d.rung, d.done), (1, Rung.some, 0));
    await say(verse, rest: .6);
    await say(verse, rest: .6);
    expect((d.rung, d.done), (Rung.more, 0));
    await say([0, 1, 3], rest: 2);
    await say([0, 1, 3], rest: 2);
    expect((slips, d.rung, d.done), (3, Rung.some, 1), reason: 'a step easier');
    await say(verse, rest: .6);
    for (var i = 0; i < 4; i++) {
      await say(verse, rest: .6);
    }
    expect((d.piece, d.rung), (1, Rung.read));
    expect(at, [1]);
    d.dispose();
    expect(ear.screenOn, isFalse);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('what he holds comes as unbroken stretches', () {
    final m = Memory();
    for (final r in const [Range(67, 1, 5), Range(67, 8, 9), Range(112, 1, 4)]) {
      final t = RangeText(q, r);
      m.take(t, List.filled(t.length, Mark.ok), today: 100);
    }
    m.lapse(67, 3, 100);
    expect(m.heldRanges(q), const [Range(67, 1, 2), Range(67, 4, 5), Range(67, 8, 9), Range(112, 1, 4)]);
    expect(m.due(q, 101).first, const Range(67, 3, 3));
    // a verse cut in the middle is not known by heart yet
    final cut = RangeText(q, const Range(2, 282, 282), most: 30), n = Memory();
    n.take(cut, List.filled(30, Mark.ok), today: 100);
    expect(n.held(2, 282), isFalse);
  });
}
