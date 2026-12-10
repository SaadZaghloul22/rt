import 'package:intl/intl.dart';

/// Number style follows the app language: "1,234.50" for ar/en/ur, "1.234,50" for id/tr,
/// "1 234,50" for fr. Digits are always Western.
String _locale = 'en_US';
String _lang = 'en';

void setNumberLang(String lang) {
  _lang = lang;
  _locale = const {'id', 'tr', 'fr'}.contains(lang) ? lang : 'en_US';
}

bool get _rtl => _lang == 'ar' || _lang == 'ur';

final _cache = <String, NumberFormat>{};

NumberFormat _fmt(String pattern) => _cache.putIfAbsent('$_locale|$pattern', () => NumberFormat(pattern, _locale));

/// Amount with thousands separators.
String money(double v, int decimals) => _fmt(decimals == 0 ? '#,##0' : '#,##0.${'0' * decimals}').format(v);

/// Amount and currency code; kept left-to-right inside Arabic and Urdu text ("1,250.00 SAR").
String moneyCur(double v, int decimals, String currency) {
  final s = '${money(v, decimals)} $currency';
  return _rtl ? '\u2066$s\u2069' : s;
}

/// Date (and time) in the app language with Western digits; 24-hour time for Urdu.
String dateText(DateTime d, {bool year = true, bool time = true}) {
  var f = year ? DateFormat.yMMMd(_lang) : DateFormat.MMMd(_lang);
  if (time) f = _lang == 'ur' ? f.add_Hm() : f.add_jm();
  return westernDigits(f.format(d));
}

String westernDigits(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩', fa = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = ar.indexOf(ch), j = fa.indexOf(ch);
    b.write(i >= 0 ? '$i' : (j >= 0 ? '$j' : ch));
  }
  return b.toString();
}

/// Grams or kilograms, at most two decimals.
String gramsText(double g) => _fmt('#,##0.##').format(g);

/// A zakat rate as a percentage: 2.5%, 2,5 % (fr), %2,5 (tr).
String pctText(double rate) {
  final v = _fmt('0.0##').format(double.parse((rate * 100).toStringAsFixed(3)));
  return switch (_locale) {
    'tr' => '%$v',
    'fr' => '$v\u00a0%',
    _ => '$v%',
  };
}

/// Parses a typed number: accepts Arabic-Indic and Persian/Urdu digits, and either "." or ","
/// as the decimal mark (the last one wins when both appear; a lone "," followed by exactly
/// three digits is read as a thousands separator).
double? parseNum(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in s.trim().split('')) {
    final i = ar.indexOf(ch);
    final j = fa.indexOf(ch);
    if (i >= 0) {
      b.write(i);
    } else if (j >= 0) {
      b.write(j);
    } else if (ch == '٫') {
      b.write('.');
    } else if (ch == '٬' || ch == "'" || ch == ' ' || ch == '\u00a0' || ch == '\u202f') {
      // grouping
    } else {
      b.write(ch);
    }
  }
  var t = b.toString();
  final dot = t.lastIndexOf('.'), comma = t.lastIndexOf(',');
  if (dot >= 0 && comma >= 0) {
    // the later mark is the decimal one
    t = dot > comma ? t.replaceAll(',', '') : t.replaceAll('.', '').replaceAll(',', '.');
  } else if (comma >= 0) {
    final parts = t.split(',');
    t = parts.length == 2 && parts[1].length != 3 ? '${parts[0]}.${parts[1]}' : t.replaceAll(',', '');
  } else if ('.'.allMatches(t).length > 1) {
    t = t.replaceAll('.', '');
  }
  final v = double.tryParse(t);
  return v == null || !v.isFinite || v < 0 ? null : v;
}

/// Short number for an input field (no trailing zeros, no separators).
String plain(double v) {
  if (v == 0) return '';
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  var s = v.toStringAsFixed(4);
  while (s.endsWith('0')) {
    s = s.substring(0, s.length - 1);
  }
  return s.endsWith('.') ? s.substring(0, s.length - 1) : s;
}
