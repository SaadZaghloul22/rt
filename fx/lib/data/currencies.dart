/// Currency names (Arabic / English) and flags for the common currencies. Others from the
/// rates feed are still usable and shown by their ISO code.
class Cur {
  const Cur(this.code, this.flag, this.ar, this.en, {this.decimals = 2});
  final String code;
  final String flag;
  final String ar;
  final String en;
  final int decimals;

  String name(String lang) => lang == 'ar' ? ar : en;
}

const currencies = <Cur>[
  Cur('SAR', '🇸🇦', 'ريال سعودي', 'Saudi Riyal'),
  Cur('AED', '🇦🇪', 'درهم إماراتي', 'UAE Dirham'),
  Cur('KWD', '🇰🇼', 'دينار كويتي', 'Kuwaiti Dinar', decimals: 3),
  Cur('QAR', '🇶🇦', 'ريال قطري', 'Qatari Riyal'),
  Cur('OMR', '🇴🇲', 'ريال عماني', 'Omani Rial', decimals: 3),
  Cur('BHD', '🇧🇭', 'دينار بحريني', 'Bahraini Dinar', decimals: 3),
  Cur('EGP', '🇪🇬', 'جنيه مصري', 'Egyptian Pound'),
  Cur('JOD', '🇯🇴', 'دينار أردني', 'Jordanian Dinar', decimals: 3),
  Cur('IQD', '🇮🇶', 'دينار عراقي', 'Iraqi Dinar', decimals: 0),
  Cur('LBP', '🇱🇧', 'ليرة لبنانية', 'Lebanese Pound', decimals: 0),
  Cur('SYP', '🇸🇾', 'ليرة سورية', 'Syrian Pound', decimals: 0),
  Cur('YER', '🇾🇪', 'ريال يمني', 'Yemeni Rial', decimals: 0),
  Cur('SDG', '🇸🇩', 'جنيه سوداني', 'Sudanese Pound'),
  Cur('MAD', '🇲🇦', 'درهم مغربي', 'Moroccan Dirham'),
  Cur('DZD', '🇩🇿', 'دينار جزائري', 'Algerian Dinar'),
  Cur('TND', '🇹🇳', 'دينار تونسي', 'Tunisian Dinar', decimals: 3),
  Cur('LYD', '🇱🇾', 'دينار ليبي', 'Libyan Dinar', decimals: 3),
  Cur('USD', '🇺🇸', 'دولار أمريكي', 'US Dollar'),
  Cur('EUR', '🇪🇺', 'يورو', 'Euro'),
  Cur('GBP', '🇬🇧', 'جنيه إسترليني', 'British Pound'),
  Cur('INR', '🇮🇳', 'روبية هندية', 'Indian Rupee'),
  Cur('PKR', '🇵🇰', 'روبية باكستانية', 'Pakistani Rupee'),
  Cur('BDT', '🇧🇩', 'تاكا بنغلاديشي', 'Bangladeshi Taka'),
  Cur('NPR', '🇳🇵', 'روبية نيبالية', 'Nepalese Rupee'),
  Cur('LKR', '🇱🇰', 'روبية سريلانكية', 'Sri Lankan Rupee'),
  Cur('PHP', '🇵🇭', 'بيسو فلبيني', 'Philippine Peso'),
  Cur('IDR', '🇮🇩', 'روبية إندونيسية', 'Indonesian Rupiah', decimals: 0),
  Cur('MYR', '🇲🇾', 'رينغيت ماليزي', 'Malaysian Ringgit'),
  Cur('THB', '🇹🇭', 'باهت تايلندي', 'Thai Baht'),
  Cur('VND', '🇻🇳', 'دونغ فيتنامي', 'Vietnamese Dong', decimals: 0),
  Cur('CNY', '🇨🇳', 'يوان صيني', 'Chinese Yuan'),
  Cur('JPY', '🇯🇵', 'ين ياباني', 'Japanese Yen', decimals: 0),
  Cur('KRW', '🇰🇷', 'وون كوري', 'South Korean Won', decimals: 0),
  Cur('SGD', '🇸🇬', 'دولار سنغافوري', 'Singapore Dollar'),
  Cur('HKD', '🇭🇰', 'دولار هونغ كونغ', 'Hong Kong Dollar'),
  Cur('TRY', '🇹🇷', 'ليرة تركية', 'Turkish Lira'),
  Cur('IRR', '🇮🇷', 'ريال إيراني', 'Iranian Rial', decimals: 0),
  Cur('AFN', '🇦🇫', 'أفغاني', 'Afghan Afghani'),
  Cur('ETB', '🇪🇹', 'بير إثيوبي', 'Ethiopian Birr'),
  Cur('KES', '🇰🇪', 'شلن كيني', 'Kenyan Shilling'),
  Cur('UGX', '🇺🇬', 'شلن أوغندي', 'Ugandan Shilling', decimals: 0),
  Cur('TZS', '🇹🇿', 'شلن تنزاني', 'Tanzanian Shilling', decimals: 0),
  Cur('NGN', '🇳🇬', 'نايرا نيجيرية', 'Nigerian Naira'),
  Cur('GHS', '🇬🇭', 'سيدي غاني', 'Ghanaian Cedi'),
  Cur('ZAR', '🇿🇦', 'راند جنوب أفريقي', 'South African Rand'),
  Cur('SOS', '🇸🇴', 'شلن صومالي', 'Somali Shilling', decimals: 0),
  Cur('MRU', '🇲🇷', 'أوقية موريتانية', 'Mauritanian Ouguiya'),
  Cur('DJF', '🇩🇯', 'فرنك جيبوتي', 'Djiboutian Franc', decimals: 0),
  Cur('ERN', '🇪🇷', 'ناكفا إريتري', 'Eritrean Nakfa'),
  Cur('CAD', '🇨🇦', 'دولار كندي', 'Canadian Dollar'),
  Cur('AUD', '🇦🇺', 'دولار أسترالي', 'Australian Dollar'),
  Cur('NZD', '🇳🇿', 'دولار نيوزيلندي', 'New Zealand Dollar'),
  Cur('CHF', '🇨🇭', 'فرنك سويسري', 'Swiss Franc'),
  Cur('SEK', '🇸🇪', 'كرونة سويدية', 'Swedish Krona'),
  Cur('NOK', '🇳🇴', 'كرونة نرويجية', 'Norwegian Krone'),
  Cur('DKK', '🇩🇰', 'كرونة دنماركية', 'Danish Krone'),
  Cur('RUB', '🇷🇺', 'روبل روسي', 'Russian Ruble'),
  Cur('UAH', '🇺🇦', 'هريفنيا أوكرانية', 'Ukrainian Hryvnia'),
  Cur('MXN', '🇲🇽', 'بيسو مكسيكي', 'Mexican Peso'),
  Cur('BRL', '🇧🇷', 'ريال برازيلي', 'Brazilian Real'),
  Cur('UZS', '🇺🇿', 'سوم أوزبكي', 'Uzbekistani Som', decimals: 0),
  Cur('KZT', '🇰🇿', 'تينغ كازاخستاني', 'Kazakhstani Tenge'),
  Cur('AZN', '🇦🇿', 'مانات أذربيجاني', 'Azerbaijani Manat'),
  Cur('MVR', '🇲🇻', 'روفيه مالديفية', 'Maldivian Rufiyaa'),
  Cur('MMK', '🇲🇲', 'كيات ميانماري', 'Myanmar Kyat', decimals: 0),
];

final _byCode = {for (final c in currencies) c.code: c};

/// Known currency or a plain entry built from the ISO code.
Cur curOf(String code) => _byCode[code] ?? Cur(code, '🏳️', code, code);

/// Default favourites: Gulf + the main remittance corridors.
const defaultFavorites = ['SAR', 'AED', 'EGP', 'INR', 'PKR', 'PHP', 'BDT', 'USD', 'EUR'];

/// Typical remittance corridors shown as shortcuts.
const corridors = [
  ('SAR', 'EGP'),
  ('SAR', 'INR'),
  ('SAR', 'PKR'),
  ('AED', 'INR'),
  ('AED', 'PHP'),
  ('SAR', 'BDT'),
  ('KWD', 'EGP'),
  ('AED', 'PKR'),
];
