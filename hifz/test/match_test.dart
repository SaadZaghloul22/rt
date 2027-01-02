import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/ear/listener.dart';
import 'package:hifz/ear/match.dart';
import 'package:hifz/quran/quran.dart';

import 'fake_ear.dart';

void main() {
  final q = readQuran();

  test('spellings are the same as the measured version', () {
    final want = jsonDecode(File('test/spellings.json').readAsStringSync()) as Map<String, dynamic>;
    want.forEach((w, forms) => expect((spellings(w)..sort()), forms, reason: w));
  });

  test('the quick spelling key is the measured one, for every word of the Quran', () {
    final marks = RegExp('[\u0610-\u061A\u064B-\u065F\u06D6-\u06E4\u06E7-\u06ED\u0640\uFEFF\u0670]'), twice = RegExp(r'(.)\1+');
    String slow(String s) {
      var k = s.replaceAll(marks, '').replaceAll(RegExp('[أإآٱ]'), 'ا').replaceAll(RegExp('[ؤئء]'), '').replaceAll('ى', 'ي').replaceAll('ة', 'ه').replaceAll(RegExp('[^\u0621-\u064A]'), '');
      k = k.replaceAllMapped(twice, (m) => m[1]!);
      return k.endsWith('وا') ? k.substring(0, k.length - 1) : k;
    }

    final letter = RegExp('[\u0621-\u064A\u0671]'), seen = <String>{};
    var words = 0;
    for (final s in q.suras) {
      for (var a = 1; a <= s.count; a++) {
        final parts = s.verses[a - 1].split(RegExp(r'\s+')).where(letter.hasMatch).toList();
        expect([for (final w in s.words(a)) w.plain], a == 1 && s.basmala != null ? parts.sublist(4) : parts, reason: '${s.n}:$a');
        words += s.words(a).length;
        seen.addAll(parts);
      }
    }
    expect(words, greaterThan(77000));
    for (final w in [...seen, 'قالوا', 'وا', 'اا', 'abc', '', 'ى ة', '۞', 'لله', 'اللّٰه', 'آمنوا']) {
      expect(heardKey(w), slow(w), reason: w);
    }
  });

  test('real recitations get the same marks as the measured version', () {
    const code = {'-': Mark.none, 'o': Mark.ok, 's': Mark.soft, 'n': Mark.near, 'b': Mark.bad, 'm': Mark.miss};
    final all = jsonDecode(File('test/fixtures.json').readAsStringSync()) as List;
    expect(all.length, 60);
    for (final f in all) {
      final t = RangeText(q, Range(f['s'] as int, f['from'] as int, f['to'] as int)), h = heardWords(f['heard'] as String);
      final j = judge(t.passage, h), why = '${t.range.code} ${f['state']}';
      expect(j.state, [for (final c in (f['state'] as String).split('')) code[c]], reason: why);
      expect(j.extra, f['extra'], reason: why);
      expect(j.last, f['last'], reason: why);
      final at = [for (var i = 0; i < h.length; i++) Span(i * .6, i * .6 + .5)], d = doubts(j, at, h.length * .6);
      expect(d.length, (f['doubts'] as List).length, reason: why);
      for (final (i, x) in (f['doubts'] as List).indexed) {
        expect([d[i].first, d[i].last], [x[0], x[1]], reason: why);
        expect(d[i].from, closeTo(x[2] as num, .011));
        expect(d[i].to, closeTo(x[3] as num, .011));
      }
      if (d.isNotEmpty) expect(settle(j, t.passage, d.first, heardWords(f['again'] as String)), f['cleared'], reason: why);
    }
  });

  test('following word by word gives the same answer as judging the whole', () {
    final all = jsonDecode(File('test/fixtures.json').readAsStringSync()) as List;
    for (final f in all.take(20)) {
      final t = RangeText(q, Range(f['s'] as int, f['from'] as int, f['to'] as int)), h = heardWords(f['heard'] as String), live = Follower(t.passage);
      for (var n = 1; n <= h.length; n += 2) {
        final now = [...h.take(n), if (n % 3 == 0) 'كلام', if (n % 4 == 0) h[n - 1]]; // the last words keep changing
        final a = live.judge(now), b = judge(t.passage, now);
        expect(a.state, b.state, reason: '${t.range.code} $n');
        expect([a.last, a.extra], [b.last, b.extra]);
      }
    }
  });

  test('the opening is not part of the verses', () {
    expect(openingLength(heardWords('أعوذ بالله من الشيطان الرجيم بسم الله الرحمن الرحيم قل هو الله احد'), basmala: false), 9);
    expect(openingLength(heardWords('بسم الله الرحمن الرحيم قل هو'), basmala: false), 4);
    expect(openingLength(heardWords('أعوذ بالله من الشيطان الرجيم بسم الله الرحمن الرحيم الحمد'), basmala: true), 5);
    expect(openingLength(heardWords('قل هو الله احد'), basmala: false), 0);
  });

  test('every word of the Quran can be compared, and the text is complete', () {
    expect(q.suras.length, 114);
    expect(q.suras.fold(0, (a, s) => a + s.count), 6236);
    for (final s in q.suras) {
      for (var a = 1; a <= s.count; a++) {
        final w = s.words(a);
        expect(w, isNotEmpty, reason: '${s.n}:$a');
        for (final x in w) {
          expect(spellings(x.plain).any((f) => f.isNotEmpty), isTrue, reason: '${s.n}:$a ${x.plain}');
          expect(judge(Passage([x.plain]), [spellings(x.plain).last]).state.single, Mark.ok, reason: x.plain);
        }
        // nothing of the verse is lost on the screen
        final shown = [if (a == 1 && s.basmala != null) s.basmala!, for (final x in w) x.shown].join(' ');
        expect(shown, s.verses[a - 1].split(RegExp(r'\s+')).where((x) => x.isNotEmpty).join(' '), reason: '${s.n}:$a');
      }
    }
    expect([for (var j = 1; j <= 30; j++) for (final r in q.juz(j)) r.count].fold(0, (a, b) => a + b), 6236);
  });

  test('symbols become words with times', () {
    final w = decodeWords([1024, 0, 0, 1, 1024, 1024, 2, 1024, 3, 1024], ['▁قل', 'وا', '▁هو', '،'], 1);
    expect([for (final x in w) x.text], ['قلوا', 'هو،']);
    expect(w.first.from, closeTo(.1, .001));
    expect(w.first.to, closeTo(.4, .001));
  });

  test('long passages stay quick', () {
    final t = RangeText(q, const Range(2, 1, 37)), words = [for (final f in t.passage.forms) f.last], clock = Stopwatch()..start();
    final j = judge(t.passage, words);
    expect(j.state.every((m) => m == Mark.ok), isTrue);
    expect(clock.elapsedMilliseconds, lessThan(4000));
  });
}
