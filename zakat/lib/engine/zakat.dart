/// Pure zakat arithmetic (no I/O): used by the screens and the tests.
library;

const troyOunceGrams = 31.1035;

/// Gold nisab: 20 mithqal = 85 g of pure gold.
const goldNisabGrams = 85.0;

/// Silver nisab: 200 dirham = 595 g of pure silver.
const silverNisabGrams = 595.0;

/// 2.5% for a lunar (hijri) year.
const lunarRate = 0.025;

/// A solar year is about 11 days longer, so the rate is scaled: 2.5% × 365.2422 / 354.3671.
const solarRate = 0.025 * 365.2422 / 354.3671;

const karats = [24, 22, 21, 18, 14];

/// Purity of a karat (21K = 21/24 = 0.875).
double purity(int karat) => karat / 24;

enum NisabBasis { gold, silver }

enum YearType { lunar, solar }

/// Gram prices in the user's currency.
class Prices {
  const Prices({required this.gold24, required this.silver});
  final double gold24;
  final double silver;

  bool get valid => gold24 > 0 && silver > 0;

  /// From spot prices in USD per troy ounce and the USD → local rate.
  factory Prices.fromSpot({required double xauUsdOz, required double xagUsdOz, required double usdToLocal}) => Prices(
        gold24: xauUsdOz / troyOunceGrams * usdToLocal,
        silver: xagUsdOz / troyOunceGrams * usdToLocal,
      );
}

/// What the user owns and owes, in the local currency (gold and silver in grams).
class Holdings {
  const Holdings({
    this.cash = 0,
    this.bank = 0,
    this.deposits = 0,
    this.goldSaved = const {},
    this.goldWorn = const {},
    this.silver = 0,
    this.stocks = 0,
    this.trade = 0,
    this.receivables = 0,
    this.other = 0,
    this.debts = 0,
    this.bills = 0,
  });

  final double cash, bank, deposits;

  /// Karat → grams of gold kept as savings (bars, coins, investment).
  final Map<int, double> goldSaved;

  /// Karat → grams of jewellery worn for personal use.
  final Map<int, double> goldWorn;

  /// Grams of pure silver.
  final double silver;
  final double stocks, trade, receivables, other;

  /// Debts and bills due now (deducted).
  final double debts, bills;

  static const fields = ['cash', 'bank', 'deposits', 'silver', 'stocks', 'trade', 'receivables', 'other', 'debts', 'bills'];

  double value(String f) => switch (f) {
        'cash' => cash,
        'bank' => bank,
        'deposits' => deposits,
        'silver' => silver,
        'stocks' => stocks,
        'trade' => trade,
        'receivables' => receivables,
        'other' => other,
        'debts' => debts,
        'bills' => bills,
        _ => 0,
      };

  Holdings copyWithField(String f, double v) => Holdings(
        cash: f == 'cash' ? v : cash,
        bank: f == 'bank' ? v : bank,
        deposits: f == 'deposits' ? v : deposits,
        goldSaved: goldSaved,
        goldWorn: goldWorn,
        silver: f == 'silver' ? v : silver,
        stocks: f == 'stocks' ? v : stocks,
        trade: f == 'trade' ? v : trade,
        receivables: f == 'receivables' ? v : receivables,
        other: f == 'other' ? v : other,
        debts: f == 'debts' ? v : debts,
        bills: f == 'bills' ? v : bills,
      );

  Holdings withGold({Map<int, double>? saved, Map<int, double>? worn}) => Holdings(
        cash: cash,
        bank: bank,
        deposits: deposits,
        goldSaved: saved ?? goldSaved,
        goldWorn: worn ?? goldWorn,
        silver: silver,
        stocks: stocks,
        trade: trade,
        receivables: receivables,
        other: other,
        debts: debts,
        bills: bills,
      );

  bool get isEmpty =>
      fields.every((f) => value(f) == 0) && goldSaved.values.every((g) => g == 0) && goldWorn.values.every((g) => g == 0);

  Map<String, dynamic> toJson() => {
        for (final f in fields) f: value(f),
        'gs': {for (final e in goldSaved.entries) '${e.key}': e.value},
        'gw': {for (final e in goldWorn.entries) '${e.key}': e.value},
      };

  factory Holdings.fromJson(Map<String, dynamic> j) {
    double n(String k) {
      final v = j[k];
      return v is num && v.isFinite && v >= 0 ? v.toDouble() : 0;
    }

    Map<int, double> grams(Object? m) {
      final out = <int, double>{};
      if (m is Map) {
        m.forEach((k, v) {
          final kt = int.tryParse('$k');
          if (kt != null && karats.contains(kt) && v is num && v.isFinite && v > 0) out[kt] = v.toDouble();
        });
      }
      return out;
    }

    return Holdings(
      cash: n('cash'),
      bank: n('bank'),
      deposits: n('deposits'),
      goldSaved: grams(j['gs']),
      goldWorn: grams(j['gw']),
      silver: n('silver'),
      stocks: n('stocks'),
      trade: n('trade'),
      receivables: n('receivables'),
      other: n('other'),
      debts: n('debts'),
      bills: n('bills'),
    );
  }
}

/// Options that differ between scholars; the user picks them in settings.
class ZakatOptions {
  const ZakatOptions({this.basis = NisabBasis.gold, this.jewelry = true, this.year = YearType.lunar});

  final NisabBasis basis;

  /// Whether worn jewellery is zakatable (Hanafi view, also a fatwa of the Saudi
  /// Standing Committee) or exempt (majority of Maliki, Shafi'i and Hanbali scholars).
  final bool jewelry;
  final YearType year;

  double get rate => year == YearType.lunar ? lunarRate : solarRate;
}

/// One line of the result: what it is worth and the zakat on it.
class Part {
  const Part(this.key, this.value);
  final String key;
  final double value;
}

class ZakatResult {
  const ZakatResult({
    required this.parts,
    required this.assets,
    required this.deductions,
    required this.net,
    required this.nisab,
    required this.rate,
    required this.zakat,
    required this.goldPureGrams,
    required this.jewelryValue,
    required this.jewelryCounted,
  });

  /// Zakatable assets by kind (only those above zero).
  final List<Part> parts;
  final double assets;
  final double deductions;

  /// Assets minus deductions, never below zero.
  final double net;
  final double nisab;
  final double rate;

  /// Zero when [net] is below the nisab.
  final double zakat;
  final double goldPureGrams;

  /// Value of worn jewellery, and whether it was counted.
  final double jewelryValue;
  final bool jewelryCounted;

  bool get due => net >= nisab && net > 0;

  /// How much more is needed to reach the nisab (0 when due).
  double get shortOfNisab => due ? 0 : (nisab - net).clamp(0, double.infinity).toDouble();
}

double gramsTotal(Map<int, double> m) => m.values.fold(0, (a, b) => a + b);

/// Grams of pure gold in a karat → grams map.
double pureGrams(Map<int, double> m) => m.entries.fold(0, (a, e) => a + e.value * purity(e.key));

double nisabValue(Prices p, NisabBasis b) => b == NisabBasis.gold ? goldNisabGrams * p.gold24 : silverNisabGrams * p.silver;

/// All zakatable wealth is added together to reach the nisab (the common practice
/// today), debts due now are deducted, and 2.5% is due on the remainder.
ZakatResult calculate(Holdings h, Prices p, ZakatOptions o) {
  final savedPure = pureGrams(h.goldSaved);
  final wornPure = pureGrams(h.goldWorn);
  final jewelryValue = wornPure * p.gold24;
  final goldValue = savedPure * p.gold24 + (o.jewelry ? jewelryValue : 0);
  final parts = <Part>[
    Part('money', h.cash + h.bank + h.deposits),
    Part('gold', goldValue),
    Part('silver', h.silver * p.silver),
    Part('stocks', h.stocks),
    Part('trade', h.trade),
    Part('receivables', h.receivables),
    Part('other', h.other),
  ].where((x) => x.value > 0).toList();
  final assets = parts.fold<double>(0, (a, x) => a + x.value);
  final deductions = h.debts + h.bills;
  final net = (assets - deductions).clamp(0, double.infinity).toDouble();
  final nisab = nisabValue(p, o.basis);
  final due = net >= nisab && net > 0;
  return ZakatResult(
    parts: parts,
    assets: assets,
    deductions: deductions,
    net: net,
    nisab: nisab,
    rate: o.rate,
    zakat: due ? net * o.rate : 0,
    goldPureGrams: savedPure + (o.jewelry ? wornPure : 0),
    jewelryValue: jewelryValue,
    jewelryCounted: o.jewelry,
  );
}

/// Zakat al-Fitr: one sa' of staple food per person (about 2.5–3 kg), or its value.
class Fitr {
  const Fitr({required this.people, required this.perPerson, required this.kgPerPerson});
  final int people;

  /// Value of one person's sa' in the local currency.
  final double perPerson;
  final double kgPerPerson;

  double get total => people * perPerson;
  double get kg => people * kgPerPerson;
}
