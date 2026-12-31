import 'package:intl/intl.dart';

/// Amounts are stored as whole thousandths of the currency unit, so 3-decimal
/// currencies (KWD, BHD, OMR…) are exact and no floating point reaches the ledger.
const unit = 1000;

const _eastern = '٠١٢٣٤٥٦٧٨٩';
const _persian = '۰۱۲۳۴۵۶۷۸۹';

/// Turns Arabic-Indic and Persian digits into 0-9.
String latinDigits(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    final i = _eastern.indexOf(ch);
    final j = _persian.indexOf(ch);
    b.write(i >= 0 ? '$i' : (j >= 0 ? '$j' : ch));
  }
  return b.toString();
}

/// Reads what the user typed ("1,250.5", "١٢٥٠٫٥", "1250,5") into thousandths.
/// Returns null for anything that is not a positive amount with at most [decimals] decimals.
int? parseAmount(String input, {int decimals = 2}) {
  var s = latinDigits(input.trim()).replaceAll('٫', '.').replaceAll('٬', '').replaceAll(' ', '');
  if (s.isEmpty) return null;
  // "1,250" is thousands; a single comma followed by 1-3 digits at the end is a decimal comma.
  final comma = RegExp(r'^\d+,\d{1,3}$');
  if (!s.contains('.') && comma.hasMatch(s) && s.split(',').last.length != 3) {
    s = s.replaceAll(',', '.');
  } else {
    s = s.replaceAll(',', '');
  }
  if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(s)) return null;
  final parts = s.split('.');
  final frac = parts.length > 1 ? parts[1] : '';
  if (frac.length > decimals) return null;
  final whole = int.tryParse(parts[0]);
  if (whole == null || whole > 999999999999) return null;
  final f = frac.isEmpty ? 0 : int.parse(frac.padRight(3, '0').substring(0, 3));
  final v = whole * unit + f;
  return v > 0 ? v : null;
}

/// "1,250.50" style text for a thousandths amount (always positive; the sign is shown by colour and words).
String amountText(int milli, {int decimals = 2}) {
  final v = milli.abs() / unit;
  final pattern = decimals == 0 ? '#,##0' : '#,##0.${'0' * decimals}';
  var s = NumberFormat(pattern, 'en').format(v);
  // Drop ".00" on whole amounts so lists stay calm; keep real fractions.
  if (decimals > 0 && milli.abs() % unit == 0) s = s.substring(0, s.length - decimals - 1);
  return s;
}

/// A quantity without trailing zeros: "3", "1.5", "0.25".
String qtyText(int milli) => amountInput(milli, decimals: 3);

/// Amount with the currency: "1,250 ر.س" in Arabic/Urdu, "SAR 1,250" in English.
String money(int milli, {required String symbol, required String lang, int decimals = 2}) {
  final a = amountText(milli, decimals: decimals);
  return lang == 'en' ? '$symbol $a' : '$a $symbol';
}

/// Value for an amount text field (no grouping, so it can be edited).
String amountInput(int milli, {int decimals = 2}) {
  final whole = milli.abs() ~/ unit;
  final frac = milli.abs() % unit;
  if (frac == 0 || decimals == 0) return '$whole';
  final f = frac.toString().padLeft(3, '0').substring(0, decimals).replaceFirst(RegExp(r'0+$'), '');
  return f.isEmpty ? '$whole' : '$whole.$f';
}

/// A phone number that keeps its digits in order inside Arabic text.
String ltrPhone(String phone) => '\u2066${latinDigits(phone.trim())}\u2069';

DateTime dayStart(DateTime d) => DateTime(d.year, d.month, d.day);

String dateText(DateTime d, String lang) => latinDigits(DateFormat('d MMM yyyy', lang).format(d));

String shortDate(DateTime d, String lang) {
  final now = DateTime.now();
  final f = d.year == now.year ? DateFormat('d MMM', lang) : DateFormat('d MMM yyyy', lang);
  return latinDigits(f.format(d));
}

String monthText(DateTime d, String lang) => latinDigits(DateFormat('MMMM yyyy', lang).format(d));

/// Normalised text for search: no diacritics, one form of alef/yeh/teh marbuta, lower case.
String searchKey(String s) {
  var t = latinDigits(s).toLowerCase().trim();
  t = t.replaceAll(RegExp('[ً-ْٰـ]'), '');
  t = t.replaceAll(RegExp('[أإآٱ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه').replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
  t = t.replaceAll('ی', 'ي').replaceAll('ک', 'ك').replaceAll('ہ', 'ه');
  return t.replaceAll(RegExp(r'\s+'), ' ');
}

/// The number to put in a wa.me link, or null when there is no usable phone.
/// Local numbers ("0551234567", "551234567") get the shop country's code.
String? waNumber(String phone, String dial) {
  var s = latinDigits(phone).trim();
  final plus = s.startsWith('+');
  s = s.replaceAll(RegExp(r'\D'), '');
  if (s.length < 6) return null;
  if (plus) return s;
  if (s.startsWith('00')) return s.substring(2);
  if (dial.isNotEmpty && s.startsWith(dial) && s.length >= dial.length + 8) return s;
  if (s.startsWith('0')) s = s.substring(1);
  return dial.isEmpty ? s : '$dial$s';
}
