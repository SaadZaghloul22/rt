/// Countries offered, with their currency and names in the six app languages.
class Country {
  const Country(this.code, this.flag, this.currency, this.decimals, this.names);

  /// ISO 3166 code (EU for the eurozone), used as the saved choice.
  final String code;
  final String flag;

  /// ISO 4217 currency code.
  final String currency;

  /// Decimals shown for amounts.
  final int decimals;

  /// ar, en, fr, tr, id, ur.
  final List<String> names;

  String name(String lang) => names[langIndex(lang)];
}

const appLangs = ['ar', 'en', 'ur', 'id', 'tr', 'fr'];

int langIndex(String lang) => switch (lang) {
      'ar' => 0,
      'en' => 1,
      'fr' => 2,
      'tr' => 3,
      'id' => 4,
      'ur' => 5,
      _ => 1,
    };

const countries = <Country>[
  Country('SA', '🇸🇦', 'SAR', 2, ['السعودية', 'Saudi Arabia', 'Arabie saoudite', 'Suudi Arabistan', 'Arab Saudi', 'سعودی عرب']),
  Country('AE', '🇦🇪', 'AED', 2, ['الإمارات', 'United Arab Emirates', 'Émirats arabes unis', 'Birleşik Arap Emirlikleri', 'Uni Emirat Arab', 'متحدہ عرب امارات']),
  Country('KW', '🇰🇼', 'KWD', 3, ['الكويت', 'Kuwait', 'Koweït', 'Kuveyt', 'Kuwait', 'کویت']),
  Country('QA', '🇶🇦', 'QAR', 2, ['قطر', 'Qatar', 'Qatar', 'Katar', 'Qatar', 'قطر']),
  Country('BH', '🇧🇭', 'BHD', 3, ['البحرين', 'Bahrain', 'Bahreïn', 'Bahreyn', 'Bahrain', 'بحرین']),
  Country('OM', '🇴🇲', 'OMR', 3, ['عُمان', 'Oman', 'Oman', 'Umman', 'Oman', 'عمان']),
  Country('EG', '🇪🇬', 'EGP', 2, ['مصر', 'Egypt', 'Égypte', 'Mısır', 'Mesir', 'مصر']),
  Country('JO', '🇯🇴', 'JOD', 3, ['الأردن', 'Jordan', 'Jordanie', 'Ürdün', 'Yordania', 'اردن']),
  Country('IQ', '🇮🇶', 'IQD', 0, ['العراق', 'Iraq', 'Irak', 'Irak', 'Irak', 'عراق']),
  Country('LB', '🇱🇧', 'LBP', 0, ['لبنان', 'Lebanon', 'Liban', 'Lübnan', 'Lebanon', 'لبنان']),
  Country('SY', '🇸🇾', 'SYP', 0, ['سوريا', 'Syria', 'Syrie', 'Suriye', 'Suriah', 'شام']),
  Country('PS', '🇵🇸', 'ILS', 2, ['فلسطين', 'Palestine', 'Palestine', 'Filistin', 'Palestina', 'فلسطین']),
  Country('YE', '🇾🇪', 'YER', 0, ['اليمن', 'Yemen', 'Yémen', 'Yemen', 'Yaman', 'یمن']),
  Country('SD', '🇸🇩', 'SDG', 0, ['السودان', 'Sudan', 'Soudan', 'Sudan', 'Sudan', 'سوڈان']),
  Country('LY', '🇱🇾', 'LYD', 3, ['ليبيا', 'Libya', 'Libye', 'Libya', 'Libya', 'لیبیا']),
  Country('TN', '🇹🇳', 'TND', 3, ['تونس', 'Tunisia', 'Tunisie', 'Tunus', 'Tunisia', 'تیونس']),
  Country('DZ', '🇩🇿', 'DZD', 2, ['الجزائر', 'Algeria', 'Algérie', 'Cezayir', 'Aljazair', 'الجزائر']),
  Country('MA', '🇲🇦', 'MAD', 2, ['المغرب', 'Morocco', 'Maroc', 'Fas', 'Maroko', 'مراکش']),
  Country('MR', '🇲🇷', 'MRU', 2, ['موريتانيا', 'Mauritania', 'Mauritanie', 'Moritanya', 'Mauritania', 'موریتانیہ']),
  Country('SO', '🇸🇴', 'SOS', 0, ['الصومال', 'Somalia', 'Somalie', 'Somali', 'Somalia', 'صومالیہ']),
  Country('TR', '🇹🇷', 'TRY', 2, ['تركيا', 'Türkiye', 'Turquie', 'Türkiye', 'Turki', 'ترکیہ']),
  Country('PK', '🇵🇰', 'PKR', 0, ['باكستان', 'Pakistan', 'Pakistan', 'Pakistan', 'Pakistan', 'پاکستان']),
  Country('IN', '🇮🇳', 'INR', 2, ['الهند', 'India', 'Inde', 'Hindistan', 'India', 'بھارت']),
  Country('BD', '🇧🇩', 'BDT', 2, ['بنغلاديش', 'Bangladesh', 'Bangladesh', 'Bangladeş', 'Bangladesh', 'بنگلہ دیش']),
  Country('AF', '🇦🇫', 'AFN', 0, ['أفغانستان', 'Afghanistan', 'Afghanistan', 'Afganistan', 'Afganistan', 'افغانستان']),
  Country('IR', '🇮🇷', 'IRR', 0, ['إيران', 'Iran', 'Iran', 'İran', 'Iran', 'ایران']),
  Country('ID', '🇮🇩', 'IDR', 0, ['إندونيسيا', 'Indonesia', 'Indonésie', 'Endonezya', 'Indonesia', 'انڈونیشیا']),
  Country('MY', '🇲🇾', 'MYR', 2, ['ماليزيا', 'Malaysia', 'Malaisie', 'Malezya', 'Malaysia', 'ملائیشیا']),
  Country('BN', '🇧🇳', 'BND', 2, ['بروناي', 'Brunei', 'Brunei', 'Brunei', 'Brunei', 'برونائی']),
  Country('SG', '🇸🇬', 'SGD', 2, ['سنغافورة', 'Singapore', 'Singapour', 'Singapur', 'Singapura', 'سنگاپور']),
  Country('UZ', '🇺🇿', 'UZS', 0, ['أوزبكستان', 'Uzbekistan', 'Ouzbékistan', 'Özbekistan', 'Uzbekistan', 'ازبکستان']),
  Country('KZ', '🇰🇿', 'KZT', 0, ['كازاخستان', 'Kazakhstan', 'Kazakhstan', 'Kazakistan', 'Kazakhstan', 'قازقستان']),
  Country('AZ', '🇦🇿', 'AZN', 2, ['أذربيجان', 'Azerbaijan', 'Azerbaïdjan', 'Azerbaycan', 'Azerbaijan', 'آذربائیجان']),
  Country('NG', '🇳🇬', 'NGN', 0, ['نيجيريا', 'Nigeria', 'Nigeria', 'Nijerya', 'Nigeria', 'نائجیریا']),
  Country('SN', '🇸🇳', 'XOF', 0, ['السنغال', 'Senegal', 'Sénégal', 'Senegal', 'Senegal', 'سینیگال']),
  Country('ML', '🇲🇱', 'XOF', 0, ['مالي', 'Mali', 'Mali', 'Mali', 'Mali', 'مالی']),
  Country('KE', '🇰🇪', 'KES', 0, ['كينيا', 'Kenya', 'Kenya', 'Kenya', 'Kenya', 'کینیا']),
  Country('TZ', '🇹🇿', 'TZS', 0, ['تنزانيا', 'Tanzania', 'Tanzanie', 'Tanzanya', 'Tanzania', 'تنزانیہ']),
  Country('ET', '🇪🇹', 'ETB', 2, ['إثيوبيا', 'Ethiopia', 'Éthiopie', 'Etiyopya', 'Etiopia', 'ایتھوپیا']),
  Country('ZA', '🇿🇦', 'ZAR', 2, ['جنوب أفريقيا', 'South Africa', 'Afrique du Sud', 'Güney Afrika', 'Afrika Selatan', 'جنوبی افریقہ']),
  Country('GB', '🇬🇧', 'GBP', 2, ['بريطانيا', 'United Kingdom', 'Royaume-Uni', 'Birleşik Krallık', 'Inggris', 'برطانیہ']),
  Country('EU', '🇪🇺', 'EUR', 2, ['منطقة اليورو', 'Eurozone', 'Zone euro', 'Euro Bölgesi', 'Zona Euro', 'یورو زون']),
  Country('CH', '🇨🇭', 'CHF', 2, ['سويسرا', 'Switzerland', 'Suisse', 'İsviçre', 'Swiss', 'سوئٹزرلینڈ']),
  Country('SE', '🇸🇪', 'SEK', 2, ['السويد', 'Sweden', 'Suède', 'İsveç', 'Swedia', 'سویڈن']),
  Country('NO', '🇳🇴', 'NOK', 2, ['النرويج', 'Norway', 'Norvège', 'Norveç', 'Norwegia', 'ناروے']),
  Country('DK', '🇩🇰', 'DKK', 2, ['الدنمارك', 'Denmark', 'Danemark', 'Danimarka', 'Denmark', 'ڈنمارک']),
  Country('RU', '🇷🇺', 'RUB', 2, ['روسيا', 'Russia', 'Russie', 'Rusya', 'Rusia', 'روس']),
  Country('US', '🇺🇸', 'USD', 2, ['أمريكا', 'United States', 'États-Unis', 'Amerika Birleşik Devletleri', 'Amerika Serikat', 'امریکہ']),
  Country('CA', '🇨🇦', 'CAD', 2, ['كندا', 'Canada', 'Canada', 'Kanada', 'Kanada', 'کینیڈا']),
  Country('AU', '🇦🇺', 'AUD', 2, ['أستراليا', 'Australia', 'Australie', 'Avustralya', 'Australia', 'آسٹریلیا']),
  Country('NZ', '🇳🇿', 'NZD', 2, ['نيوزيلندا', 'New Zealand', 'Nouvelle-Zélande', 'Yeni Zelanda', 'Selandia Baru', 'نیوزی لینڈ']),
];

/// Eurozone members, so a phone set to one of them picks "EU".
const euroMembers = {'DE', 'FR', 'IT', 'ES', 'NL', 'BE', 'AT', 'IE', 'PT', 'FI', 'GR', 'LU', 'SK', 'SI', 'EE', 'LV', 'LT', 'MT', 'CY', 'HR'};

Country countryByCode(String? code) {
  final c = euroMembers.contains(code) ? 'EU' : code;
  return countries.firstWhere((x) => x.code == c, orElse: () => countries.first);
}

bool hasCountry(String? code) => code != null && (euroMembers.contains(code) || countries.any((x) => x.code == code));

/// Currencies pegged to the US dollar at an official fixed rate.
const pegs = <String, double>{
  'USD': 1,
  'AED': 3.6725,
  'SAR': 3.75,
  'QAR': 3.64,
  'OMR': 0.3845,
  'BHD': 0.376,
  'JOD': 0.709,
};
