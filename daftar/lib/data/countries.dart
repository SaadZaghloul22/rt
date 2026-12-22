/// Where the shop is: sets the phone code used for WhatsApp links and the currency.
class Country {
  final String code;
  final String dial;
  final String currency;
  final int decimals;
  final Map<String, String> names;
  final Map<String, String> symbols;
  const Country(this.code, this.dial, this.currency, this.decimals, this.names, this.symbols);

  String name(String lang) => names[lang] ?? names['en']!;

  /// Arabic and Urdu screens show the local symbol; English shows the ISO code.
  String symbol(String lang) => symbols[lang] ?? symbols['en'] ?? currency;
}

const countries = <Country>[
  Country('SA', '966', 'SAR', 2, {'ar': 'السعودية', 'en': 'Saudi Arabia', 'ur': 'سعودی عرب'}, {'ar': 'ر.س', 'ur': 'ریال', 'en': 'SAR'}),
  Country('AE', '971', 'AED', 2, {'ar': 'الإمارات', 'en': 'United Arab Emirates', 'ur': 'متحدہ عرب امارات'}, {'ar': 'د.إ', 'ur': 'درہم', 'en': 'AED'}),
  Country('KW', '965', 'KWD', 3, {'ar': 'الكويت', 'en': 'Kuwait', 'ur': 'کویت'}, {'ar': 'د.ك', 'ur': 'دینار', 'en': 'KWD'}),
  Country('QA', '974', 'QAR', 2, {'ar': 'قطر', 'en': 'Qatar', 'ur': 'قطر'}, {'ar': 'ر.ق', 'ur': 'ریال', 'en': 'QAR'}),
  Country('BH', '973', 'BHD', 3, {'ar': 'البحرين', 'en': 'Bahrain', 'ur': 'بحرین'}, {'ar': 'د.ب', 'ur': 'دینار', 'en': 'BHD'}),
  Country('OM', '968', 'OMR', 3, {'ar': 'عُمان', 'en': 'Oman', 'ur': 'عمان'}, {'ar': 'ر.ع', 'ur': 'ریال', 'en': 'OMR'}),
  Country('EG', '20', 'EGP', 2, {'ar': 'مصر', 'en': 'Egypt', 'ur': 'مصر'}, {'ar': 'ج.م', 'ur': 'پاؤنڈ', 'en': 'EGP'}),
  Country('JO', '962', 'JOD', 3, {'ar': 'الأردن', 'en': 'Jordan', 'ur': 'اردن'}, {'ar': 'د.أ', 'ur': 'دینار', 'en': 'JOD'}),
  Country('IQ', '964', 'IQD', 0, {'ar': 'العراق', 'en': 'Iraq', 'ur': 'عراق'}, {'ar': 'د.ع', 'ur': 'دینار', 'en': 'IQD'}),
  Country('YE', '967', 'YER', 0, {'ar': 'اليمن', 'en': 'Yemen', 'ur': 'یمن'}, {'ar': 'ر.ي', 'ur': 'ریال', 'en': 'YER'}),
  Country('SY', '963', 'SYP', 0, {'ar': 'سوريا', 'en': 'Syria', 'ur': 'شام'}, {'ar': 'ل.س', 'ur': 'پاؤنڈ', 'en': 'SYP'}),
  Country('LB', '961', 'LBP', 0, {'ar': 'لبنان', 'en': 'Lebanon', 'ur': 'لبنان'}, {'ar': 'ل.ل', 'ur': 'پاؤنڈ', 'en': 'LBP'}),
  Country('PS', '970', 'ILS', 2, {'ar': 'فلسطين', 'en': 'Palestine', 'ur': 'فلسطین'}, {'ar': '₪', 'ur': '₪', 'en': 'ILS'}),
  Country('LY', '218', 'LYD', 3, {'ar': 'ليبيا', 'en': 'Libya', 'ur': 'لیبیا'}, {'ar': 'د.ل', 'ur': 'دینار', 'en': 'LYD'}),
  Country('SD', '249', 'SDG', 0, {'ar': 'السودان', 'en': 'Sudan', 'ur': 'سوڈان'}, {'ar': 'ج.س', 'ur': 'پاؤنڈ', 'en': 'SDG'}),
  Country('TN', '216', 'TND', 3, {'ar': 'تونس', 'en': 'Tunisia', 'ur': 'تیونس'}, {'ar': 'د.ت', 'ur': 'دینار', 'en': 'TND'}),
  Country('DZ', '213', 'DZD', 0, {'ar': 'الجزائر', 'en': 'Algeria', 'ur': 'الجزائر'}, {'ar': 'د.ج', 'ur': 'دینار', 'en': 'DZD'}),
  Country('MA', '212', 'MAD', 2, {'ar': 'المغرب', 'en': 'Morocco', 'ur': 'مراکش'}, {'ar': 'د.م', 'ur': 'درہم', 'en': 'MAD'}),
  Country('MR', '222', 'MRU', 0, {'ar': 'موريتانيا', 'en': 'Mauritania', 'ur': 'موریتانیہ'}, {'ar': 'أ.م', 'ur': 'اوقیہ', 'en': 'MRU'}),
  Country('TD', '235', 'XAF', 0, {'ar': 'تشاد', 'en': 'Chad', 'ur': 'چاڈ'}, {'ar': 'فرنك', 'ur': 'فرانک', 'en': 'XAF'}),
  Country('PK', '92', 'PKR', 0, {'ar': 'باكستان', 'en': 'Pakistan', 'ur': 'پاکستان'}, {'ar': 'روبية', 'ur': 'روپے', 'en': 'PKR'}),
  Country('IN', '91', 'INR', 2, {'ar': 'الهند', 'en': 'India', 'ur': 'بھارت'}, {'ar': '₹', 'ur': '₹', 'en': 'INR'}),
  Country('BD', '880', 'BDT', 0, {'ar': 'بنغلاديش', 'en': 'Bangladesh', 'ur': 'بنگلہ دیش'}, {'ar': '৳', 'ur': '৳', 'en': 'BDT'}),
  Country('TR', '90', 'TRY', 2, {'ar': 'تركيا', 'en': 'Türkiye', 'ur': 'ترکیہ'}, {'ar': '₺', 'ur': '₺', 'en': 'TRY'}),
  Country('ID', '62', 'IDR', 0, {'ar': 'إندونيسيا', 'en': 'Indonesia', 'ur': 'انڈونیشیا'}, {'ar': 'Rp', 'ur': 'Rp', 'en': 'IDR'}),
  Country('MY', '60', 'MYR', 2, {'ar': 'ماليزيا', 'en': 'Malaysia', 'ur': 'ملائیشیا'}, {'ar': 'RM', 'ur': 'RM', 'en': 'MYR'}),
  Country('GB', '44', 'GBP', 2, {'ar': 'بريطانيا', 'en': 'United Kingdom', 'ur': 'برطانیہ'}, {'ar': '£', 'ur': '£', 'en': 'GBP'}),
  Country('US', '1', 'USD', 2, {'ar': 'أمريكا', 'en': 'United States', 'ur': 'امریکہ'}, {'ar': '\$', 'ur': '\$', 'en': 'USD'}),
  Country('EU', '', 'EUR', 2, {'ar': 'دول اليورو', 'en': 'Eurozone', 'ur': 'یورو زون'}, {'ar': '€', 'ur': '€', 'en': 'EUR'}),
];

bool hasCountry(String? code) => code != null && countries.any((c) => c.code == code);

Country countryByCode(String? code) => countries.firstWhere((c) => c.code == code, orElse: () => countries.first);
