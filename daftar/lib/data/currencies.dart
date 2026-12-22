import 'countries.dart';

/// A currency an amount can be in besides the shop's own.
///
/// Entries store '' for the shop's currency, an ISO code ("USD") for another one,
/// or '#' plus a name the owner typed ("#جرام ذهب") for their own unit.
class Currency {
  final String code;
  final int decimals;
  final Country? country;
  const Currency(this.code, this.decimals, [this.country]);

  bool get custom => code.startsWith('#');

  /// What stands next to the amount. Urdu names several currencies "ریال" or "دینار",
  /// so those show the ISO code instead and two currencies never look the same.
  String symbol(String lang) {
    if (custom) return code.substring(1);
    final c = country;
    if (c == null) return code;
    final s = c.symbol(lang);
    return countries.where((x) => x.symbol(lang) == s).length > 1 ? code : s;
  }
}

Currency currencyOf(String code) {
  if (code.startsWith('#')) return Currency(code, 3);
  for (final c in countries) {
    if (c.currency == code) return Currency(code, c.decimals, c);
  }
  return Currency(code, 2);
}

/// Code for a unit named by the owner, or null when the name is empty.
String? customCurrency(String name) {
  final n = name.replaceAll('#', '').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (n.isEmpty) return null;
  return '#${n.length > 16 ? n.substring(0, 16).trim() : n}';
}
