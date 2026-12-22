import '../ir/codes.dart';

/// The kinds of device, in the order the add screen shows them.
enum Kind {
  ac('مكيف'),
  tv('تلفزيون'),
  fan('مروحة'),
  box('رسيفر أو بوكس'),
  audio('سماعات وصوت'),
  projector('بروجيكتور');

  final String label;
  const Kind(this.label);
}

/// Air conditioner brands and the protocols documented for them
/// (the brand table of IRremoteESP8266, checked 2026-12).
const acBrands = <String, List<String>>{
  'Samsung': ['SAMSUNG_AC'],
  'LG': ['LG2_2', 'LG2_3', 'LG_1'],
  'Carrier': ['COOLIX', 'MIDEA', 'TOSHIBA_AC', 'CARRIER_AC64'],
  'Midea': ['COOLIX', 'MIDEA'],
  'Gree': ['GREE_1', 'GREE_2', 'KELVINATOR'],
  'Sharp': ['SHARP_AC_1', 'SHARP_AC_2', 'KELVINATOR'],
  'Toshiba': ['TOSHIBA_AC'],
  'Haier': ['HAIER_AC_YRW02_1', 'HAIER_AC', 'HAIER_AC160', 'HAIER_AC176_1'],
  'Hisense': ['KELON'],
  'TCL': ['TCL112AC_1', 'TCL112AC_2'],
  'AUX': ['ELECTRA_AC'],
  'Panasonic': ['PANASONIC_AC_4', 'PANASONIC_AC_1', 'PANASONIC_AC_5'],
  'Hitachi': ['HITACHI_AC424', 'HITACHI_AC344', 'HITACHI_AC', 'HITACHI_AC1_1'],
  'O General': ['FUJITSU_AC_1', 'FUJITSU_AC_2'],
  'Fujitsu': ['FUJITSU_AC_1', 'FUJITSU_AC_2'],
  'Daikin': ['DAIKIN', 'DAIKIN2', 'DAIKIN216', 'DAIKIN160', 'DAIKIN152'],
  'Mitsubishi Electric': ['MITSUBISHI_AC'],
  'Mitsubishi Heavy': ['MITSUBISHI_HEAVY_152', 'MITSUBISHI_HEAVY_88'],
  'Kelvinator': ['KELVINATOR', 'GREE_1'],
  'Electrolux': ['ELECTRA_AC', 'TCL112AC_1'],
  'Frigidaire': ['ELECTRA_AC'],
  'Whirlpool': ['WHIRLPOOL_AC_1'],
  'Beko': ['COOLIX'],
  'Daewoo': ['TCL112AC_1', 'TCL112AC_2'],
  'General Electric': ['LG2_2', 'LG_1'],
  'Electra': ['ELECTRA_AC'],
  'AEG': ['ELECTRA_AC'],
  'Vestel': ['VESTEL_AC'],
  'Voltas': ['VOLTAS_1'],
  'Airwell': ['AIRWELL'],
  'DeLonghi': ['DELONGHI_AC'],
  'Technibel': ['TECHNIBEL_AC'],
  'Goodweather': ['GOODWEATHER'],
  'Neoclima': ['NEOCLIMA'],
  'Amana': ['GREE_1', 'GREE_2'],
  'Comfee': ['MIDEA', 'COOLIX'],
  'Lennox': ['MIDEA', 'COOLIX'],
};

/// What to try when the brand's own code is unknown: factories that build for many brands first.
const acCommon = [
  'COOLIX', 'GREE_1', 'MIDEA', 'TCL112AC_1', 'ELECTRA_AC', 'HAIER_AC_YRW02_1', 'KELVINATOR', 'GREE_2', 'KELON', //
  'HAIER_AC', 'TOSHIBA_AC', 'LG2_2', 'GOODWEATHER', 'NEOCLIMA', 'TECO', 'CARRIER_AC64', 'SHARP_AC_1', 'WHIRLPOOL_AC_1',
];

/// Brands sold here that have no published code: they are listed so people find them, and the
/// pairing screen says it is trying the common codes.
const unlisted = <Kind, List<String>>{
  Kind.ac: ['Unionaire', 'Fresh', 'Tornado', 'Power', 'White Westinghouse', 'York', 'Trane', 'Zamil', 'Super General', 'Craft', 'Nikai', 'Class Pro', 'Basic', 'Hommer', 'Falcon', 'Platinum'],
  Kind.tv: ['Tornado', 'Unionaire', 'Fresh', 'Jac', 'ATA', 'Skyworth', 'Xiaomi', 'Class Pro', 'Nikai', 'Dansat', 'Star X', 'Arrow', 'Impex', 'Gold Sun'],
  Kind.box: ['Astra', 'Tiger', 'StarSat', 'Echolink', 'GeAnt', 'Truman', 'Qmax', 'Cristor', 'Samsat', 'Gazal', 'beIN'],
  Kind.fan: ['Tornado', 'Fresh', 'Unionaire', 'Toshiba El Araby', 'Midea'],
};

const arabicNames = <String, String>{
  'Samsung': 'سامسونج', 'LG': 'إل جي', 'Carrier': 'كاريير', 'Midea': 'ميديا', 'Gree': 'جري', 'Sharp': 'شارب',
  'Toshiba': 'توشيبا', 'Haier': 'هاير', 'Hisense': 'هايسنس', 'TCL': 'تي سي إل', 'AUX': 'أوكس', 'Panasonic': 'باناسونيك',
  'Hitachi': 'هيتاشي', 'O General': 'أوجنرال', 'Fujitsu': 'فوجيتسو', 'Daikin': 'دايكن', 'Mitsubishi Electric': 'ميتسوبيشي إلكتريك',
  'Mitsubishi Heavy': 'ميتسوبيشي هيفي', 'Mitsubishi': 'ميتسوبيشي', 'Kelvinator': 'كلفينيتور', 'Electrolux': 'إلكترولوكس',
  'Frigidaire': 'فريجيدير', 'Whirlpool': 'ويرلبول', 'Beko': 'بيكو', 'Daewoo': 'دايو', 'General Electric': 'جنرال إلكتريك',
  'Electra': 'إلكترا', 'Vestel': 'فستل', 'Voltas': 'فولتاس', 'Airwell': 'إيرويل', 'DeLonghi': 'ديلونجي', 'Lennox': 'لينوكس',
  'Unionaire': 'يونيون إير', 'Fresh': 'فريش', 'Tornado': 'تورنيدو', 'Power': 'باور', 'White Westinghouse': 'وايت وستنجهاوس',
  'York': 'يورك', 'Trane': 'ترين', 'Zamil': 'الزامل', 'Super General': 'سوبر جنرال', 'Craft': 'كرافت', 'Nikai': 'نيكاي',
  'Class Pro': 'كلاس برو', 'Basic': 'بيسك', 'Hommer': 'هومر', 'Falcon': 'فالكون', 'Platinum': 'بلاتينيوم',
  'Sony': 'سوني', 'Philips': 'فيليبس', 'JVC': 'جي في سي', 'Sanyo': 'سانيو', 'Grundig': 'جروندنج', 'Thomson': 'تومسون',
  'Telefunken': 'تليفونكن', 'Westinghouse': 'وستنجهاوس', 'Akai': 'أكاي', 'Pioneer': 'بايونير', 'Funai': 'فوناي', 'Sencor': 'سنكور',
  'Blaupunkt': 'بلاوبنكت', 'Kraft': 'كرافت', 'Jac': 'جاك', 'ATA': 'أتا', 'Skyworth': 'سكاي وورث', 'Xiaomi': 'شاومي', 'Dansat': 'دانسات',
  'Star X': 'ستار إكس', 'Arrow': 'أرو', 'Impex': 'إمبكس', 'Gold Sun': 'جولد صن', 'Astra': 'أسترا', 'Tiger': 'تايجر',
  'StarSat': 'ستار سات', 'Echolink': 'إيكولينك', 'GeAnt': 'جيون', 'Truman': 'ترومان', 'Qmax': 'كيوماكس', 'Cristor': 'كريستور',
  'Samsat': 'سامسات', 'Gazal': 'غزال', 'beIN': 'بي إن', 'Huawei': 'هواوي', 'Amazon': 'أمازون', 'Roku': 'روكو', 'Orange': 'أورنج',
  'Honeywell': 'هانيويل', 'Dyson': 'دايسون', 'KDK': 'كيه دي كيه', 'Rowenta': 'روينتا', 'Tefal': 'تيفال', 'Midea fan': 'ميديا',
  'Toshiba El Araby': 'توشيبا العربي', 'Yamaha': 'ياماها', 'Bose': 'بوز', 'JBL': 'جي بي إل', 'Harman Kardon': 'هارمان كاردون',
  'Denon': 'دينون', 'Marantz': 'مارانتز', 'Onkyo': 'أونكيو', 'Edifier': 'إديفاير', 'Creative': 'كرييتف', 'Epson': 'إبسون',
  'BenQ': 'بنكيو', 'Acer': 'إيسر', 'Optoma': 'أوبتوما', 'ViewSonic': 'فيوسونيك', 'Canon': 'كانون', 'Casio': 'كاسيو', 'NEC': 'إن إي سي',
  'Dell': 'ديل', 'Anker': 'أنكر',
};

/// Shown first, in this order; the rest follow alphabetically.
const _popular = <Kind, List<String>>{
  Kind.ac: ['Carrier', 'Sharp', 'Unionaire', 'Gree', 'LG', 'Samsung', 'Midea', 'Fresh', 'Toshiba', 'Haier', 'Hisense', 'TCL', 'Tornado', 'O General', 'Panasonic', 'Hitachi', 'Zamil', 'York', 'Mitsubishi Electric', 'Daikin', 'Super General', 'AUX', 'Power', 'White Westinghouse'],
  Kind.tv: ['Samsung', 'LG', 'Toshiba', 'Sony', 'TCL', 'Hisense', 'Sharp', 'Tornado', 'Unionaire', 'Haier', 'Panasonic', 'Philips', 'Jac', 'ATA', 'Skyworth', 'Xiaomi', 'JVC', 'Hitachi', 'Daewoo', 'Grundig', 'Sanyo', 'Class Pro', 'Nikai', 'Dansat'],
  Kind.fan: ['Toshiba El Araby', 'Tornado', 'Fresh', 'Unionaire', 'Midea', 'Honeywell', 'Dyson', 'KDK', 'Rowenta', 'Tefal'],
  Kind.box: ['Astra', 'Tiger', 'StarSat', 'Echolink', 'GeAnt', 'Truman', 'beIN', 'Qmax', 'Huawei', 'Xiaomi', 'Amazon', 'Roku'],
  Kind.audio: ['Sony', 'Samsung', 'LG', 'Philips', 'Yamaha', 'JBL', 'Bose', 'Pioneer', 'Panasonic', 'Edifier'],
  Kind.projector: ['Epson', 'BenQ', 'Optoma', 'Acer', 'ViewSonic', 'Sony', 'Samsung', 'NEC'],
};

List<String> brandsOf(Codes codes, Kind kind) {
  final known = kind == Kind.ac ? acBrands.keys : codes.remotes[kind.name]!.keys;
  final all = <String>{...known, ...?unlisted[kind]};
  final first = [for (final b in _popular[kind]!) if (all.contains(b)) b];
  final rest = all.difference(first.toSet()).toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return [...first, ...rest];
}

String brandName(String brand) => arabicNames[brand] ?? brand;

/// Matches Arabic or English, ignoring case and the Arabic letters people swap.
bool brandMatches(String brand, String query) {
  String plain(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll(RegExp(r'[\s\-_.]'), '');
  final q = plain(query);
  return q.isEmpty || plain(brand).contains(q) || plain(brandName(brand)).contains(q);
}

/// One code to try: an air conditioner protocol, or a brand's remote.
class Candidate {
  /// `ac:COOLIX` or `tv:Samsung:3`; this is what a saved remote keeps.
  final String id;

  /// False when the code comes from another brand and is only a guess.
  final bool documented;
  const Candidate(this.id, {required this.documented});
}

/// The codes to try for a brand: its own first, then the widely shared ones.
List<Candidate> candidatesFor(Codes codes, Kind kind, String brand) {
  if (kind == Kind.ac) {
    final own = acBrands[brand] ?? const <String>[];
    final rest = [...acCommon, ...codes.ac.keys].toSet().difference(own.toSet());
    return [for (final p in own) Candidate('ac:$p', documented: true), for (final p in rest) Candidate('ac:$p', documented: false)];
  }
  final cat = kind.name;
  final own = codes.remotes[cat]![brand] ?? const <Buttons>[];
  final powers = {for (final r in own) r['power']!.first};
  return [
    for (var i = 0; i < own.length; i++) Candidate('$cat:$brand:$i', documented: true),
    for (final (b, i) in codes.common[cat]!)
      if (!powers.contains(codes.remotes[cat]![b]![i]['power']!.first)) Candidate('$cat:$b:$i', documented: false),
  ];
}

Buttons buttonsOf(Codes codes, String id) {
  final p = id.split(':');
  return codes.remotes[p[0]]![p[1]]![int.parse(p[2])];
}

AcCode acOf(Codes codes, String id) => codes.ac[id.substring(3)]!;
