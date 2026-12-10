import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:zakat/services/reminder.dart';

void main() {
  test('next hijri date lands on that hijri day, today or later, within a year', () {
    for (final today in [DateTime(2026, 1, 5), DateTime(2026, 6, 20), DateTime(2027, 3, 1), DateTime(2028, 11, 30)]) {
      for (final m in [1, 6, 9, 12]) {
        for (final d in [1, 15, 29]) {
          final g = nextHijriDate(m, d, today);
          expect(g.isBefore(today), isFalse);
          expect(g.difference(today).inDays, lessThan(356));
          final h = HijriCalendar.fromDate(g);
          expect(h.hMonth, m);
          expect(h.hDay, d);
        }
      }
    }
  });

  test('day 30 falls back to the last day of a short month', () {
    final g = nextHijriDate(9, 30, DateTime(2026, 1, 1));
    final h = HijriCalendar.fromDate(g);
    expect(h.hMonth, 9);
    expect(h.hDay, anyOf(29, 30));
  });

  test('reminder never repeats on the same day after 10:00', () {
    final day = nextHijriDate(9, 1, DateTime(2026, 1, 1));
    final morning = DateTime(day.year, day.month, day.day, 8);
    expect(Reminder.nextFire(9, 1, morning), DateTime(day.year, day.month, day.day, 10));
    final noon = DateTime(day.year, day.month, day.day, 12);
    final next = Reminder.nextFire(9, 1, noon);
    expect(next.difference(noon).inDays, greaterThan(340));
    expect(HijriCalendar.fromDate(next).hMonth, 9);
    expect(HijriCalendar.fromDate(next).hDay, 1);
  });
}
