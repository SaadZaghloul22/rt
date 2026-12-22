import 'countries.dart';

const _names = <String, Map<String, String>>{
  'SAR': {'ar': 'ريال سعودي', 'en': 'Saudi riyal', 'ur': 'سعودی ریال'},
  'AED': {'ar': 'درهم إماراتي', 'en': 'UAE dirham', 'ur': 'اماراتی درہم'},
  'KWD': {'ar': 'دينار كويتي', 'en': 'Kuwaiti dinar', 'ur': 'کویتی دینار'},
  'QAR': {'ar': 'ريال قطري', 'en': 'Qatari riyal', 'ur': 'قطری ریال'},
  'BHD': {'ar': 'دينار بحريني', 'en': 'Bahraini dinar', 'ur': 'بحرینی دینار'},
  'OMR': {'ar': 'ريال عُماني', 'en': 'Omani rial', 'ur': 'عمانی ریال'},
  'EGP': {'ar': 'جنيه مصري', 'en': 'Egyptian pound', 'ur': 'مصری پاؤنڈ'},
  'JOD': {'ar': 'دينار أردني', 'en': 'Jordanian dinar', 'ur': 'اردنی دینار'},
  'IQD': {'ar': 'دينار عراقي', 'en': 'Iraqi dinar', 'ur': 'عراقی دینار'},
  'YER': {'ar': 'ريال يمني', 'en': 'Yemeni rial', 'ur': 'یمنی ریال'},
  'SYP': {'ar': 'ليرة سورية', 'en': 'Syrian pound', 'ur': 'شامی پاؤنڈ'},
  'LBP': {'ar': 'ليرة لبنانية', 'en': 'Lebanese pound', 'ur': 'لبنانی پاؤنڈ'},
  'ILS': {'ar': 'شيكل', 'en': 'Shekel', 'ur': 'شیکل'},
  'LYD': {'ar': 'دينار ليبي', 'en': 'Libyan dinar', 'ur': 'لیبیائی دینار'},
  'SDG': {'ar': 'جنيه سوداني', 'en': 'Sudanese pound', 'ur': 'سوڈانی پاؤنڈ'},
  'TND': {'ar': 'دينار تونسي', 'en': 'Tunisian dinar', 'ur': 'تیونسی دینار'},
  'DZD': {'ar': 'دينار جزائري', 'en': 'Algerian dinar', 'ur': 'الجزائری دینار'},
  'MAD': {'ar': 'درهم مغربي', 'en': 'Moroccan dirham', 'ur': 'مراکشی درہم'},
  'MRU': {'ar': 'أوقية موريتانية', 'en': 'Mauritanian ouguiya', 'ur': 'موریتانی اوقیہ'},
  'XAF': {'ar': 'فرنك وسط أفريقي', 'en': 'Central African franc', 'ur': 'وسطی افریقی فرانک'},
  'PKR': {'ar': 'روبية باكستانية', 'en': 'Pakistani rupee', 'ur': 'پاکستانی روپیہ'},
  'INR': {'ar': 'روبية هندية', 'en': 'Indian rupee', 'ur': 'بھارتی روپیہ'},
  'BDT': {'ar': 'تاكا بنغلاديشية', 'en': 'Bangladeshi taka', 'ur': 'بنگلہ دیشی ٹکا'},
  'TRY': {'ar': 'ليرة تركية', 'en': 'Turkish lira', 'ur': 'ترک لیرا'},
  'IDR': {'ar': 'روبية إندونيسية', 'en': 'Indonesian rupiah', 'ur': 'انڈونیشی روپیہ'},
  'MYR': {'ar': 'رينغيت ماليزي', 'en': 'Malaysian ringgit', 'ur': 'ملائیشین رنگٹ'},
  'GBP': {'ar': 'جنيه إسترليني', 'en': 'British pound', 'ur': 'برطانوی پاؤنڈ'},
  'USD': {'ar': 'دولار أمريكي', 'en': 'US dollar', 'ur': 'امریکی ڈالر'},
  'EUR': {'ar': 'يورو', 'en': 'Euro', 'ur': 'یورو'},
};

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

  String name(String lang) => custom ? code.substring(1) : (_names[code]?[lang] ?? _names[code]?['en'] ?? code);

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
