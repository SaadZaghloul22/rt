import 'package:intl/intl.dart';

import 'eos_math.dart';

final _money = NumberFormat('#,##0.00', 'en_US');
final _money3 = NumberFormat('#,##0.000', 'en_US');

String money(double v) => _money.format(v);

/// Amount with the country's usual decimals (three for KWD, BHD and OMR).
String moneyIn(Country c, double v) => countryInfo[c]!.decimals == 3 ? _money3.format(v) : _money.format(v);

String date(DateTime d, String lang) => DateFormat('d MMM yyyy', lang).format(d);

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
