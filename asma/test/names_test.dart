import 'dart:io';
import 'dart:math';

import 'package:asma/data/names.dart';
import 'package:asma/screens/quiz_screen.dart';
import 'package:asma/services/reminder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final names = parseNames(File('assets/data/names.json').readAsStringSync());

  test('99 names in order, each complete in every language', () {
    expect(names.length, 99);
    for (var i = 0; i < 99; i++) {
      final x = names[i];
      expect(x.n, i + 1);
      expect(x.ar.trim(), isNotEmpty);
      expect(x.lat.trim(), isNotEmpty);
      for (final l in appLangs) {
        expect(x.meaning(l).trim(), isNotEmpty, reason: '${x.n} $l');
        expect(x.note(l).trim(), isNotEmpty, reason: '${x.n} $l');
        expect(x.note(l).contains('ﷺ'), isFalse, reason: 'honorific glyph is missing from the fonts');
      }
    }
    expect(names.first.plain, 'الله');
    expect(names[1].plain, 'الرحمن');
    expect(names.last.plain, 'الصبور');
    expect({for (final x in names) x.plain}.length, 99);
  });

  test('search by Arabic with or without marks and al-, by transliteration, meaning and number', () {
    List<int> s(String q, [String lang = 'en']) => [for (final x in search(names, q, lang)) x.n];
    expect(s('الرحيم'), [3]);
    expect(s('رحيم'), [3]);
    expect(s('الرَّحِيم'), [3]);
    expect(s('rahim'), [3]);
    expect(s('Ar Rahim'), [3]);
    expect(s('merciful'), [2, 3]);
    expect(s('33'), [33]);
    expect(s('ghafur'), [35]);
    expect(s('xyz'), isEmpty);
    expect(s(''), hasLength(99));
    expect(s('Merhamet', 'tr'), contains(3));
  });

  test('name of the day moves by one each day and covers all 99', () {
    final start = DateTime(2026, 12, 10);
    final seen = <int>{};
    for (var d = 0; d < 99; d++) {
      final i = nameOfDayIndex(start.add(Duration(days: d)));
      seen.add(i);
      expect(nameOfDayIndex(start.add(Duration(days: d + 1))), (i + 1) % 99);
    }
    expect(seen.length, 99);
  });

  test('quiz: ten different names, four different options, one right answer, in every language', () {
    for (final l in appLangs) {
      for (var seed = 0; seed < 30; seed++) {
        final q = makeQuiz(names, names, l, Random(seed));
        expect(q.length, 10);
        expect({for (final x in q) x.name.n}.length, 10);
        for (final x in q) {
          expect(x.options.length, 4);
          expect(x.options.toSet().length, 4, reason: '$l ${x.name.n}');
          expect(x.options[x.answer], x.name.meaning(l));
        }
      }
    }
    // a small pool still works
    final q = makeQuiz(names.take(4).toList(), names, 'en', Random(1));
    expect(q.length, 4);
  });

  test('daily reminder: 30 days at the chosen time, starting tomorrow when the time has passed', () {
    final morning = Reminder.times(DateTime(2026, 12, 10, 7), 8, 30);
    expect(morning.length, Reminder.days);
    expect(morning.first, DateTime(2026, 12, 10, 8, 30));
    expect(morning[1], DateTime(2026, 12, 11, 8, 30));
    final evening = Reminder.times(DateTime(2026, 12, 31, 21), 8, 30);
    expect(evening.first, DateTime(2027, 1, 1, 8, 30));
    expect(evening.last, DateTime(2027, 1, 30, 8, 30));
  });
}
