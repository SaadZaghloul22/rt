import 'package:flutter_test/flutter_test.dart';
import 'package:hijri_age/core/format.dart';
import 'package:hijri_age/engine/calendar.dart';
import 'package:hijri_age/screens/calendar_screen.dart';

void main() {
  test('known Umm al-Qura dates', () {
    expect(toGregorian(const HDate(1446, 9, 1)), DateTime(2025, 3, 1)); // Ramadan 1446
    expect(toGregorian(const HDate(1446, 10, 1)), DateTime(2025, 3, 30)); // Eid al-Fitr
    expect(toGregorian(const HDate(1446, 12, 10)), DateTime(2025, 6, 6)); // Eid al-Adha
    expect(toGregorian(const HDate(1447, 1, 1)), DateTime(2025, 6, 26)); // New year 1447
    expect(toHijri(DateTime(2025, 3, 1)), const HDate(1446, 9, 1));
  });

  test('every day converts both ways, months are 29 or 30 days', () {
    for (var d = DateTime(1990, 1, 1); d.isBefore(DateTime(2040, 1, 1)); d = DateTime(d.year, d.month, d.day + 1)) {
      expect(toGregorian(toHijri(d)), d, reason: '$d');
    }
    final odd = <String>[];
    for (var y = minHijriYear; y <= maxHijriYear; y++) {
      for (var m = 1; m <= 12; m++) {
        final len = hijriMonthLength(y, m);
        expect(len, inInclusiveRange(28, 31), reason: '$y-$m');
        if (len < 29 || len > 30) odd.add('$y-$m: $len');
      }
    }
    // ignore: avoid_print
    print('months outside 29-30 days: $odd');
    // the official Umm al-Qura era is regular
    expect(odd.where((s) => int.parse(s.split('-').first) >= 1420), isEmpty);
    expect(inRange(DateTime(1930)), isFalse);
    expect(inRange(DateTime(2026, 12, 10)), isTrue);
    expect(inRange(DateTime(2080)), isFalse);
  });

  test('invalid hijri days are refused', () {
    for (var m = 1; m <= 12; m++) {
      final len = hijriMonthLength(1448, m);
      expect(toGregorian(HDate(1448, m, 30)) == null, len == 29);
      expect(toGregorian(HDate(1448, m, 31)), isNull);
    }
    expect(toGregorian(const HDate(1300, 1, 1)), isNull);
    expect(toGregorian(const HDate(1448, 13, 1)), isNull);
  });

  test('age spans count whole months first', () {
    expect(gregorianSpan(DateTime(1990, 5, 15), DateTime(2026, 12, 10)), const Span(36, 6, 25));
    expect(gregorianSpan(DateTime(2000, 1, 31), DateTime(2000, 3, 1)), const Span(0, 1, 1));
    expect(gregorianSpan(DateTime(2000, 2, 29), DateTime(2001, 2, 28)), const Span(1, 0, 0));
    expect(gregorianSpan(DateTime(2026, 12, 10), DateTime(2026, 12, 10)), const Span(0, 0, 0));
    expect(hijriSpan(const HDate(1410, 1, 1), const HDate(1448, 6, 19)), const Span(38, 5, 18));
  });

  test('next birthdays', () {
    expect(nextGregorianBirthday(DateTime(1990, 5, 15), DateTime(2026, 12, 10)), DateTime(2027, 5, 15));
    expect(nextGregorianBirthday(DateTime(1990, 12, 10), DateTime(2026, 12, 10)), DateTime(2026, 12, 10));
    expect(nextGregorianBirthday(DateTime(2000, 2, 29), DateTime(2001, 1, 1)), DateTime(2001, 2, 28));
    expect(nextGregorianBirthday(DateTime(2000, 2, 29), DateTime(2004, 1, 1)), DateTime(2004, 2, 29));
    final h = nextHijriBirthday(const HDate(1410, 9, 1), DateTime(2025, 3, 2))!;
    expect(toHijri(h), const HDate(1447, 9, 1));
  });

  test('upcoming occasions are sorted and not in the past', () {
    final today = DateTime(2026, 12, 10);
    final list = upcoming(today);
    expect(list.length, 8);
    for (var i = 0; i < list.length; i++) {
      expect(list[i].date.isBefore(today), isFalse);
      expect(toGregorian(list[i].hijri), list[i].date);
      if (i > 0) expect(list[i].date.isBefore(list[i - 1].date), isFalse);
    }
    expect(list.first.occasion, Occasion.ramadan);
  });

  test('month grid covers whole weeks with the month inside', () {
    for (final first in [0, 1, 6]) {
      for (var m = 1; m <= 12; m++) {
        final g = monthGrid(DateTime(2026, m), first);
        expect(g.length % 7, 0);
        expect(g.first.weekday % 7, first);
        expect(g.where((d) => d.month == m && d.year == 2026).length, DateTime(2026, m + 1, 0).day);
      }
    }
  });

  test('units and spans read naturally', () {
    expect(unit('ar', Unit.day, 1), 'يوم');
    expect(unit('ar', Unit.day, 2), 'يومان');
    expect(unit('ar', Unit.day, 2, genitive: true), 'يومين');
    expect(unit('ar', Unit.day, 5), '5 أيام');
    expect(unit('ar', Unit.day, 11), '11 يومًا');
    expect(unit('ar', Unit.year, 103), '103 سنوات');
    expect(unit('en', Unit.day, 1), '1 day');
    expect(unit('en', Unit.day, 1500), '1,500 days');
    expect(unit('fr', Unit.year, 1), '1 an');
    expect(unit('tr', Unit.week, 3), '3 hafta');
    expect(spanText('en', const Span(36, 0, 25)), '36 years, 25 days');
    expect(spanText('ar', const Span(36, 6, 25)), '36 سنة و6 أشهر و25 يومًا');
    expect(spanText('en', const Span(0, 0, 0)), '0 days');
    expect(relative('ar', DateTime(2026, 12, 12), DateTime(2026, 12, 10)), 'بعد يومين');
    expect(relative('en', DateTime(2026, 12, 7), DateTime(2026, 12, 10)), '3 days ago');
    expect(relative('tr', DateTime(2026, 12, 10), DateTime(2026, 12, 10)), 'Bugün');
  });
}
