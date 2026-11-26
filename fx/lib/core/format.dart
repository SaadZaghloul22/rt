import 'package:intl/intl.dart';

final _cache = <int, NumberFormat>{};

/// Number with thousands separators and [decimals] places.
String fmt(double v, [int decimals = 2]) =>
    _cache.putIfAbsent(decimals, () => NumberFormat(decimals == 0 ? '#,##0' : '#,##0.${'0' * decimals}', 'en_US')).format(v);

/// Exchange rate: enough significant digits for tiny and large rates.
String fmtRate(double r) {
  if (r >= 100) return fmt(r, 2);
  if (r >= 1) return fmt(r, 4);
  if (r >= 0.01) return r.toStringAsFixed(5);
  return r.toStringAsPrecision(4);
}

String dateTime(DateTime d, String lang) => DateFormat(lang == 'ar' ? 'd MMM yyyy، h:mm a' : 'd MMM yyyy, h:mm a', lang).format(d.toLocal());

/// Parses user input, accepting Arabic-Indic digits, the Arabic decimal mark and thousands commas.
double? parseNum(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in s.trim().split('')) {
    final i = ar.indexOf(ch), j = fa.indexOf(ch);
    if (i >= 0) {
      b.write(i);
    } else if (j >= 0) {
      b.write(j);
    } else if (ch == '٫') {
      b.write('.');
    } else if (ch == ',' || ch == '٬' || ch == ' ') {
      // thousands separator
    } else {
      b.write(ch);
    }
  }
  return double.tryParse(b.toString());
}
