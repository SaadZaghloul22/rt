import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:qudrat/quiz/generators.dart';

void main() {
  final all = [for (final k in kinds.values) ...k];

  for (final lang in ['ar', 'en']) {
    for (final kind in all) {
      test('$kind ($lang) is well formed', () {
        for (var seed = 0; seed < 400; seed++) {
          final q = Gen(Random(seed), lang).make(kind);
          final where = '$kind seed $seed: ${q.text} ${q.figure} ${q.options}';
          expect(q.options.length, 4, reason: where);
          expect(q.options.toSet().length, 4, reason: where);
          expect(q.answer, inInclusiveRange(0, 3), reason: where);
          expect(q.section, sectionOf(kind));
          for (final s in [q.text, ...q.options, q.explanation, q.figure ?? '']) {
            expect(s.contains('NaN') || s.contains('Infinity') || s.contains('null') || s.contains('′'), isFalse, reason: where);
          }
          if (!q.comparison) {
            final key = q.correct.replaceAll('%', '').replaceAll('°', '');
            expect(q.explanation.contains(key), isTrue, reason: 'explanation shows the answer — $where → ${q.explanation}');
          }
          if (lang == 'ar') {
            expect(RegExp('[A-Za-z]').hasMatch(q.text.replaceAll('π', '')), isFalse, reason: where);
          }
        }
      });
    }
  }

  group('answers are right', () {
    test('percent of', () {
      for (var seed = 0; seed < 200; seed++) {
        final q = Gen(Random(seed), 'en').percentOf();
        final m = RegExp(r'What is (\d+)% of (\d+)\?').firstMatch(q.text)!;
        expect(int.parse(q.correct), int.parse(m[1]!) * int.parse(m[2]!) ~/ 100);
      }
    });

    test('linear equations', () {
      for (var seed = 0; seed < 200; seed++) {
        final q = Gen(Random(seed), 'en').linear();
        final m = RegExp(r'If (\d+)x ([+−]) (\d+) = (-?\d+)').firstMatch(q.text)!;
        final a = int.parse(m[1]!), b = int.parse(m[3]!) * (m[2] == '−' ? -1 : 1), c = int.parse(m[4]!);
        expect(a * int.parse(q.correct) + b, c);
      }
    });

    test('hypotenuse', () {
      for (var seed = 0; seed < 200; seed++) {
        final q = Gen(Random(seed), 'en').pythagoras();
        final nums = RegExp(r'\d+').allMatches(q.text).map((m) => int.parse(m[0]!)).toList();
        final ans = int.parse(q.correct);
        if (q.text.contains('legs')) {
          expect(nums[0] * nums[0] + nums[1] * nums[1], ans * ans);
        } else {
          expect(nums[1] * nums[1] + ans * ans, nums[0] * nums[0]);
        }
      }
    });

    test('comparison answers', () {
      for (var seed = 0; seed < 300; seed++) {
        final q = Gen(Random(seed), 'en').cmpPowers();
        final m = RegExp(r'Quantity A: (.+)\nQuantity B: (.+)').firstMatch(q.figure!)!;
        num val(String s) {
          const sup = '⁰¹²³⁴⁵⁶⁷⁸⁹';
          final base = int.parse(RegExp(r'^\d+').firstMatch(s)![0]!);
          final e = int.parse(s.substring('$base'.length).split('').map((c) => sup.indexOf(c)).join());
          return pow(base, e);
        }

        final a = val(m[1]!), b = val(m[2]!);
        expect(q.answer, a > b ? 0 : (a < b ? 1 : 2));
      }
    });
  });

  test('sessions have no repeats and cover sections', () {
    final qs = buildSession(Random(7), 'ar', 20);
    expect(qs.length, 20);
    expect({for (final q in qs) q.text + (q.figure ?? '')}.length, 20);
    expect({for (final q in qs) q.section}.length, greaterThanOrEqualTo(4));
  });
}
