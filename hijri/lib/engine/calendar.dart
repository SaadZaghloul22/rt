import 'package:hijri/hijri_calendar.dart';

/// A day in the Umm al-Qura hijri calendar.
class HDate implements Comparable<HDate> {
  const HDate(this.y, this.m, this.d);
  final int y, m, d;

  @override
  bool operator ==(Object other) => other is HDate && other.y == y && other.m == m && other.d == d;

  @override
  int get hashCode => Object.hash(y, m, d);

  @override
  int compareTo(HDate other) => y != other.y ? y.compareTo(other.y) : (m != other.m ? m.compareTo(other.m) : d.compareTo(other.d));

  @override
  String toString() => '$y-$m-$d';
}

/// Years covered by the Umm al-Qura tables.
const minHijriYear = 1356, maxHijriYear = 1500;

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole days from [a] to [b] (calendar days, safe across daylight-saving changes).
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

DateTime _g(int y, int m, int d) {
  final g = HijriCalendar().hijriToGregorian(y, m, d);
  return DateTime(g.year, g.month, g.day);
}

/// First and last Gregorian days the tables cover.
final DateTime minGregorian = _g(minHijriYear, 1, 1);
final DateTime maxGregorian = _g(maxHijriYear, 12, 1).add(Duration(days: hijriMonthLength(maxHijriYear, 12) - 1));

bool inRange(DateTime d) {
  final x = dateOnly(d);
  return !x.isBefore(minGregorian) && !x.isAfter(maxGregorian);
}

/// Days in a hijri month: 29 or 30 (a few months of the older, reconstructed tables
/// before 1420 AH differ).
int hijriMonthLength(int y, int m) {
  if (y == maxHijriYear && m == 12) {
    // no next month in the tables: the 30th exists if it maps back to Dhu al-Hijjah
    try {
      final last = HijriCalendar.fromDate(_g(y, 12, 1).add(const Duration(days: 29)));
      return last.hMonth == 12 ? 30 : 29;
    } catch (_) {
      return 29;
    }
  }
  final first = _g(y, m, 1);
  final next = m == 12 ? _g(y + 1, 1, 1) : _g(y, m + 1, 1);
  return daysBetween(first, next);
}

HDate toHijri(DateTime g) {
  final h = HijriCalendar.fromDate(dateOnly(g));
  return HDate(h.hYear, h.hMonth, h.hDay);
}

/// Null when the day does not exist (a 30th in a 29-day month) or is out of the tables.
DateTime? toGregorian(HDate h) {
  if (h.y < minHijriYear || h.y > maxHijriYear || h.m < 1 || h.m > 12 || h.d < 1 || h.d > 31) return null;
  if (h.d > hijriMonthLength(h.y, h.m)) return null;
  return _g(h.y, h.m, 1).add(Duration(days: h.d - 1));
}

/// Years, months and days between two dates, counted the usual way (birthday to birthday).
class Span {
  const Span(this.years, this.months, this.days);
  final int years, months, days;

  @override
  bool operator ==(Object other) => other is Span && other.years == years && other.months == months && other.days == days;

  @override
  int get hashCode => Object.hash(years, months, days);

  @override
  String toString() => '${years}y ${months}m ${days}d';
}

int _gDays(int y, int m) => DateTime(y, m + 1, 0).day;

/// [d] moved by [k] months; the day is kept, or the month's last day when it is shorter.
DateTime addMonths(DateTime d, int k) {
  final t = d.year * 12 + (d.month - 1) + k;
  final y = t ~/ 12, m = t % 12 + 1;
  final day = d.day > _gDays(y, m) ? _gDays(y, m) : d.day;
  return DateTime(y, m, day);
}

/// Gregorian span from [from] to [to] ([to] not before [from]): whole months first, as a
/// birthday is counted (31 Jan → 28 Feb is one month), then the remaining days.
Span gregorianSpan(DateTime from, DateTime to) {
  final a = dateOnly(from), b = dateOnly(to);
  var months = (b.year - a.year) * 12 + (b.month - a.month);
  if (addMonths(a, months).isAfter(b)) months--;
  if (months < 0) months = 0;
  final days = daysBetween(addMonths(a, months), b);
  return Span(months ~/ 12, months % 12, days < 0 ? 0 : days);
}

/// [h] moved by [k] hijri months, the day clamped to the month's length.
HDate addHijriMonths(HDate h, int k) {
  final t = h.y * 12 + (h.m - 1) + k;
  final y = t ~/ 12, m = t % 12 + 1;
  final len = hijriMonthLength(y, m);
  return HDate(y, m, h.d > len ? len : h.d);
}

/// Hijri span between two hijri dates inside the tables ([to] not before [from]).
Span hijriSpan(HDate from, HDate to) {
  var months = (to.y - from.y) * 12 + (to.m - from.m);
  if (addHijriMonths(from, months).compareTo(to) > 0) months--;
  if (months < 0) months = 0;
  final days = daysBetween(toGregorian(addHijriMonths(from, months))!, toGregorian(to)!);
  return Span(months ~/ 12, months % 12, days < 0 ? 0 : days);
}

/// The next Gregorian birthday on or after [today]; 29 February falls on 28 February
/// in common years.
DateTime nextGregorianBirthday(DateTime birth, DateTime today) {
  final t = dateOnly(today);
  DateTime on(int y) => DateTime(y, birth.month, birth.month == 2 && birth.day == 29 && _gDays(y, 2) == 28 ? 28 : birth.day);
  final b = on(t.year);
  return b.isBefore(t) ? on(t.year + 1) : b;
}

/// The next hijri birthday on or after [today]; a 30th falls on the 29th in short months.
DateTime? nextHijriBirthday(HDate birth, DateTime today) {
  final t = dateOnly(today);
  var y = toHijri(t).y;
  for (var i = 0; i < 2; i++, y++) {
    if (y > maxHijriYear) return null;
    final d = birth.d.clamp(1, hijriMonthLength(y, birth.m));
    final g = toGregorian(HDate(y, birth.m, d))!;
    if (!g.isBefore(t)) return g;
  }
  return null;
}

/// Fixed-date occasions of the hijri year.
enum Occasion { newYear, ashura, ramadan, lastTen, fitr, dhulHijjah, arafah, adha }

const occasionDays = <Occasion, (int, int)>{
  Occasion.newYear: (1, 1),
  Occasion.ashura: (1, 10),
  Occasion.ramadan: (9, 1),
  Occasion.lastTen: (9, 21),
  Occasion.fitr: (10, 1),
  Occasion.dhulHijjah: (12, 1),
  Occasion.arafah: (12, 9),
  Occasion.adha: (12, 10),
};

class Upcoming {
  const Upcoming(this.occasion, this.hijri, this.date);
  final Occasion occasion;
  final HDate hijri;
  final DateTime date;
}

/// The next occasions from [today] on (today included), soonest first.
List<Upcoming> upcoming(DateTime today, {int count = 8}) {
  final t = dateOnly(today);
  final y0 = toHijri(t).y;
  final out = <Upcoming>[];
  for (var y = y0; y <= y0 + 2 && y <= maxHijriYear; y++) {
    for (final e in occasionDays.entries) {
      final h = HDate(y, e.value.$1, e.value.$2);
      final g = toGregorian(h);
      if (g != null && !g.isBefore(t)) out.add(Upcoming(e.key, h, g));
    }
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out.take(count).toList();
}
