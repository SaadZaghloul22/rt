import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/format.dart';
import '../data/countries.dart';
import '../engine/zakat.dart';
import '../services/price_service.dart';

/// A saved calculation.
class Saved {
  const Saved({required this.at, required this.currency, required this.decimals, required this.net, required this.zakat, required this.nisab});
  final DateTime at;
  final String currency;
  final int decimals;
  final double net, zakat, nisab;

  Map<String, dynamic> toJson() => {'at': at.millisecondsSinceEpoch, 'c': currency, 'd': decimals, 'n': net, 'z': zakat, 's': nisab};

  static Saved? fromJson(Map<String, dynamic> j) {
    final at = j['at'], n = j['n'], z = j['z'], s = j['s'];
    if (at is! int || n is! num || z is! num || s is! num) return null;
    return Saved(
      at: DateTime.fromMillisecondsSinceEpoch(at),
      currency: '${j['c'] ?? ''}',
      decimals: (j['d'] as num?)?.toInt() ?? 2,
      net: n.toDouble(),
      zakat: z.toDouble(),
      nisab: s.toDouble(),
    );
  }
}

enum PriceState { idle, loading, failed }

/// Settings, inputs and history — on the device only.
class AppState extends ChangeNotifier {
  AppState(this.prefs, {String? defaultLang, String? defaultCountry, PriceService? prices}) : _service = prices ?? PriceService(prefs) {
    final l = prefs.getString('lang');
    lang = appLangs.contains(l) ? l! : (appLangs.contains(defaultLang) ? defaultLang! : 'en');
    setNumberLang(lang);
    themeMode = (prefs.getInt('theme') ?? 0).clamp(0, 2);
    country = countryByCode(prefs.getString('country') ?? defaultCountry);
    basis = prefs.getString('basis') == 'silver' ? NisabBasis.silver : NisabBasis.gold;
    jewelry = prefs.getBool('jewelry') ?? true;
    year = prefs.getString('year') == 'solar' ? YearType.solar : YearType.lunar;
    try {
      holdings = Holdings.fromJson(jsonDecode(prefs.getString('holdings') ?? '{}') as Map<String, dynamic>);
    } catch (_) {}
    manualGold = prefs.getDouble('m_gold');
    manualSilver = prefs.getDouble('m_silver');
    manualCurrency = prefs.getString('m_cur');
    for (final s in prefs.getStringList('saved') ?? const <String>[]) {
      try {
        final x = Saved.fromJson(jsonDecode(s) as Map<String, dynamic>);
        if (x != null) saved.add(x);
      } catch (_) {}
    }
    people = (prefs.getInt('people') ?? 1).clamp(1, 99);
    perPerson = prefs.getDouble('per_person') ?? 0;
    kgPerPerson = prefs.getDouble('kg') == 3.0 ? 3.0 : 2.5;
    reminderOn = prefs.getBool('rem_on') ?? false;
    remMonth = (prefs.getInt('rem_m') ?? 9).clamp(1, 12);
    remDay = (prefs.getInt('rem_d') ?? 1).clamp(1, 30);
    quote = _service.cached;
  }

  final SharedPreferences prefs;
  final PriceService _service;

  late String lang;
  late int themeMode;
  late Country country;
  late NisabBasis basis;
  late bool jewelry;
  late YearType year;
  Holdings holdings = const Holdings();
  final saved = <Saved>[];
  static const maxSaved = 60;

  /// Prices typed by the user, in [manualCurrency] (used instead of the live ones).
  double? manualGold, manualSilver;
  String? manualCurrency;

  Quote? quote;
  PriceState priceState = PriceState.idle;

  late int people;
  late double perPerson;
  late double kgPerPerson;

  late bool reminderOn;
  late int remMonth, remDay;

  Timer? _saveTimer;

  ZakatOptions get options => ZakatOptions(basis: basis, jewelry: jewelry, year: year);

  bool get manual => manualGold != null && manualSilver != null && manualCurrency == country.currency;

  /// Gram prices in the chosen currency: typed ones first, then the live quote.
  Prices? get prices {
    if (manual) return Prices(gold24: manualGold!, silver: manualSilver!);
    final q = quote;
    if (q == null) return null;
    final r = q.rate(country.currency);
    if (r == null) return null;
    return Prices.fromSpot(xauUsdOz: q.xau, xagUsdOz: q.xag, usdToLocal: r);
  }

  ZakatResult? get result {
    final p = prices;
    return p == null || !p.valid ? null : calculate(holdings, p, options);
  }

  Future<void> refreshPrices() async {
    if (priceState == PriceState.loading) return;
    priceState = PriceState.loading;
    notifyListeners();
    try {
      quote = await _service.fetch();
      priceState = PriceState.idle;
    } catch (_) {
      priceState = PriceState.failed;
    }
    notifyListeners();
  }

  void setLang(String v) {
    if (!appLangs.contains(v)) return;
    lang = v;
    setNumberLang(v);
    prefs.setString('lang', v);
    notifyListeners();
  }

  void setTheme(int v) {
    themeMode = v.clamp(0, 2);
    prefs.setInt('theme', themeMode);
    notifyListeners();
  }

  void setCountry(Country c) {
    country = c;
    prefs.setString('country', c.code);
    notifyListeners();
  }

  void setBasis(NisabBasis b) {
    basis = b;
    prefs.setString('basis', b.name);
    notifyListeners();
  }

  void setJewelry(bool v) {
    jewelry = v;
    prefs.setBool('jewelry', v);
    notifyListeners();
  }

  void setYear(YearType y) {
    year = y;
    prefs.setString('year', y.name);
    notifyListeners();
  }

  void setManualPrices(double gold, double silver) {
    manualGold = gold;
    manualSilver = silver;
    manualCurrency = country.currency;
    prefs.setDouble('m_gold', gold);
    prefs.setDouble('m_silver', silver);
    prefs.setString('m_cur', country.currency);
    notifyListeners();
  }

  void clearManualPrices() {
    manualGold = null;
    manualSilver = null;
    manualCurrency = null;
    prefs.remove('m_gold');
    prefs.remove('m_silver');
    prefs.remove('m_cur');
    notifyListeners();
  }

  void setField(String f, double v) => _setHoldings(holdings.copyWithField(f, v));

  void setGold(bool worn, int karat, double grams) {
    final m = Map<int, double>.of(worn ? holdings.goldWorn : holdings.goldSaved);
    if (grams > 0) {
      m[karat] = grams;
    } else {
      m.remove(karat);
    }
    _setHoldings(worn ? holdings.withGold(worn: m) : holdings.withGold(saved: m));
  }

  void clearHoldings() => _setHoldings(const Holdings(), now: true);

  void restoreHoldings(Holdings h) => _setHoldings(h, now: true);

  void _setHoldings(Holdings h, {bool now = false}) {
    holdings = h;
    _saveTimer?.cancel();
    if (now) {
      prefs.setString('holdings', jsonEncode(h.toJson()));
    } else {
      _saveTimer = Timer(const Duration(milliseconds: 400), () => prefs.setString('holdings', jsonEncode(holdings.toJson())));
    }
    notifyListeners();
  }

  void save(ZakatResult r) {
    saved.insert(0, Saved(at: DateTime.now(), currency: country.currency, decimals: country.decimals, net: r.net, zakat: r.zakat, nisab: r.nisab));
    if (saved.length > maxSaved) saved.removeRange(maxSaved, saved.length);
    _persistSaved();
  }

  void deleteSaved(int i) {
    if (i < 0 || i >= saved.length) return;
    saved.removeAt(i);
    _persistSaved();
  }

  void clearSaved() {
    saved.clear();
    _persistSaved();
  }

  void _persistSaved() {
    prefs.setStringList('saved', [for (final s in saved) jsonEncode(s.toJson())]);
    notifyListeners();
  }

  void setPeople(int v) {
    people = v.clamp(1, 99);
    prefs.setInt('people', people);
    notifyListeners();
  }

  void setPerPerson(double v) {
    perPerson = v < 0 ? 0 : v;
    prefs.setDouble('per_person', perPerson);
    notifyListeners();
  }

  void setKg(double v) {
    kgPerPerson = v == 3.0 ? 3.0 : 2.5;
    prefs.setDouble('kg', kgPerPerson);
    notifyListeners();
  }

  void setReminder({required bool on, int? month, int? day}) {
    reminderOn = on;
    if (month != null) remMonth = month.clamp(1, 12);
    if (day != null) remDay = day.clamp(1, 30);
    prefs.setBool('rem_on', on);
    prefs.setInt('rem_m', remMonth);
    prefs.setInt('rem_d', remDay);
    notifyListeners();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }
}
