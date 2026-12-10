import 'package:intl/intl.dart';

import '../engine/calendar.dart';
import '../l10n/strings.dart';

String westernDigits(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩', fa = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = ar.indexOf(ch), j = fa.indexOf(ch);
    b.write(i >= 0 ? '$i' : (j >= 0 ? '$j' : ch));
  }
  return b.toString();
}

/// Whole number with the language's thousands separator, Western digits.
String count(int n, String lang) =>
    NumberFormat('#,##0', const {'id', 'tr', 'fr'}.contains(lang) ? lang : 'en_US').format(n);

String hijriMonth(String lang, int m) {
  final list = tx(lang, 'h_months').split(',');
  return list.length == 12 ? list[(m - 1).clamp(0, 11)] : '$m';
}

/// "20 Jumada al-Akhirah 1448 AH".
String hijriText(String lang, HDate h) => '${h.d} ${hijriMonth(lang, h.m)} ${h.y} ${tx(lang, 'ah')}'.trim();

/// "10 December 2026" (with "م" in Arabic).
String gregText(String lang, DateTime d) => '${westernDigits(DateFormat.yMMMMd(lang).format(d))} ${tx(lang, 'ce')}'.trim();

String weekday(String lang, DateTime d) => DateFormat.EEEE(lang).format(d);

String monthYear(String lang, DateTime d) => westernDigits(DateFormat.yMMMM(lang).format(d));

enum Unit { year, month, week, day }

/// "1 year", "3 أيام", "11 يومًا", "5 jours" …
/// [genitive]: the Arabic dual after a preposition ("بعد يومين").
String unit(String lang, Unit u, int n, {bool genitive = false}) {
  final c = count(n, lang);
  switch (lang) {
    case 'ar':
      final f = switch (u) {
        Unit.year => ('سنة', 'سنتان', 'سنوات', 'سنة'),
        Unit.month => ('شهر', 'شهران', 'أشهر', 'شهرًا'),
        Unit.week => ('أسبوع', 'أسبوعان', 'أسابيع', 'أسبوعًا'),
        Unit.day => ('يوم', 'يومان', 'أيام', 'يومًا'),
      };
      if (n == 1) return f.$1;
      if (n == 2) {
        return genitive
            ? switch (u) {
                Unit.year => 'سنتين',
                Unit.month => 'شهرين',
                Unit.week => 'أسبوعين',
                Unit.day => 'يومين',
              }
            : f.$2;
      }
      final r = n % 100;
      return '$c ${r >= 3 && r <= 10 || n == 0 ? f.$3 : f.$4}';
    case 'ur':
      final w = switch (u) {
        Unit.year => 'سال',
        Unit.month => n == 1 ? 'مہینہ' : 'مہینے',
        Unit.week => n == 1 ? 'ہفتہ' : 'ہفتے',
        Unit.day => 'دن',
      };
      return '$c $w';
    case 'tr':
      return '$c ${const {Unit.year: 'yıl', Unit.month: 'ay', Unit.week: 'hafta', Unit.day: 'gün'}[u]}';
    case 'id':
      return '$c ${const {Unit.year: 'tahun', Unit.month: 'bulan', Unit.week: 'minggu', Unit.day: 'hari'}[u]}';
    case 'fr':
      final one = n <= 1;
      final w = switch (u) {
        Unit.year => one ? 'an' : 'ans',
        Unit.month => 'mois',
        Unit.week => one ? 'semaine' : 'semaines',
        Unit.day => one ? 'jour' : 'jours',
      };
      return '$c $w';
    default:
      final w = switch (u) {
        Unit.year => 'year',
        Unit.month => 'month',
        Unit.week => 'week',
        Unit.day => 'day',
      };
      return '$c ${n == 1 ? w : '${w}s'}';
  }
}

/// "36 years, 6 months, 25 days" — zero parts left out.
String spanText(String lang, Span s) {
  final parts = [
    if (s.years > 0) unit(lang, Unit.year, s.years),
    if (s.months > 0) unit(lang, Unit.month, s.months),
    if (s.days > 0 || (s.years == 0 && s.months == 0)) unit(lang, Unit.day, s.days),
  ];
  final sep = switch (lang) {
    'ar' => ' و',
    'ur' => '، ',
    'tr' => ' ',
    _ => ', ',
  };
  return parts.join(sep);
}

/// "In 23 days" / "3 days ago" / "Today".
String relative(String lang, DateTime d, DateTime today) {
  final n = daysBetween(today, d);
  if (n == 0) return tx(lang, 'is_today');
  return tx(lang, n > 0 ? 'in_n' : 'ago_n', {'n': unit(lang, Unit.day, n.abs(), genitive: true)});
}
