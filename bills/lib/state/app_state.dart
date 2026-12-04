import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/tariffs.dart';

/// A saved bill estimate.
class SavedBill {
  final DateTime at;
  final String regionId, tariffId, label;
  final double kwh, total;
  final int days;
  final Utility utility;

  const SavedBill({
    this.utility = Utility.power,
    required this.at,
    required this.regionId,
    required this.tariffId,
    required this.kwh,
    required this.total,
    this.days = 30,
    this.label = '',
  });

  Map<String, dynamic> toJson() => {
        'at': at.millisecondsSinceEpoch,
        'r': regionId,
        't': tariffId,
        'k': kwh,
        'v': total,
        'd': days,
        'l': label,
        'u': utility.name,
      };

  factory SavedBill.fromJson(Map<String, dynamic> j) => SavedBill(
        at: DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
        regionId: j['r'] as String,
        tariffId: j['t'] as String? ?? '',
        kwh: (j['k'] as num).toDouble(),
        total: (j['v'] as num).toDouble(),
        days: (j['d'] as num? ?? 30).toInt(),
        label: j['l'] as String? ?? '',
        utility: j['u'] == 'water' ? Utility.water : Utility.power,
      );
}

/// A household appliance in the usage estimator.
class Appliance {
  final String kind;
  final String name;
  final double watts, hours;
  final int qty;

  const Appliance({required this.kind, this.name = '', required this.watts, required this.hours, this.qty = 1});

  /// kWh in [days] days.
  double kwh(int days) => watts * hours * qty * days / 1000;

  Appliance copyWith({double? watts, double? hours, int? qty, String? name}) =>
      Appliance(kind: kind, name: name ?? this.name, watts: watts ?? this.watts, hours: hours ?? this.hours, qty: qty ?? this.qty);

  Map<String, dynamic> toJson() => {'k': kind, 'n': name, 'w': watts, 'h': hours, 'q': qty};

  factory Appliance.fromJson(Map<String, dynamic> j) => Appliance(
        kind: j['k'] as String,
        name: j['n'] as String? ?? '',
        watts: (j['w'] as num).toDouble(),
        hours: (j['h'] as num).toDouble(),
        qty: (j['q'] as num? ?? 1).toInt(),
      );
}

/// Settings, last inputs, saved bills and the appliance list — on the device only.
class AppState extends ChangeNotifier {
  final SharedPreferences prefs;
  AppState(this.prefs, {String? defaultLang, String? defaultRegion}) {
    lang = prefs.getString('lang') ?? defaultLang ?? 'ar';
    themeMode = prefs.getInt('theme') ?? 0;
    regionId = prefs.getString('region') ?? defaultRegion;
    utility = prefs.getString('utility') == 'water' ? Utility.water : Utility.power;
    kwhText = prefs.getString('kwh') ?? '';
    waterText = prefs.getString('water_amount') ?? '';
    for (final r in prefs.getStringList('vat_on') ?? const <String>[]) {
      vatOn.add(r);
    }
    days = prefs.getInt('days') ?? 30;
    otherFees = prefs.getDouble('other') ?? 0;
    customFixed = prefs.getDouble('custom_fixed');
    _readMap('tariff_by_region', tariffByRegion);
    _readMap('profile_by_region', profileByRegion);
    _readMap('fixed_by_region', fixedByRegion);
    try {
      final m = jsonDecode(prefs.getString('surcharges') ?? '{}') as Map<String, dynamic>;
      m.forEach((k, v) => surcharges[k] = (v as num).toDouble());
    } catch (_) {}
    for (final s in prefs.getStringList('history') ?? const <String>[]) {
      try {
        history.add(SavedBill.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {}
    }
    final ap = prefs.getStringList('appliances');
    if (ap != null) {
      for (final s in ap) {
        try {
          appliances.add(Appliance.fromJson(jsonDecode(s) as Map<String, dynamic>));
        } catch (_) {}
      }
    }
  }

  static const maxHistory = 60;

  String lang = 'ar';
  int themeMode = 0;
  String? regionId;
  Utility utility = Utility.power;
  String kwhText = '';
  String waterText = '';

  /// Regions where the user switched on the optional VAT.
  final Set<String> vatOn = {};
  int days = 30;
  double otherFees = 0;
  double? customFixed;
  final Map<String, String> tariffByRegion = {};
  final Map<String, String> profileByRegion = {};
  final Map<String, String> fixedByRegion = {};

  /// Surcharge overrides, keyed "tariffId/surchargeId".
  final Map<String, double> surcharges = {};
  final List<SavedBill> history = [];
  final List<Appliance> appliances = [];

  void _readMap(String key, Map<String, String> into) {
    try {
      final m = jsonDecode(prefs.getString(key) ?? '{}') as Map<String, dynamic>;
      m.forEach((k, v) => into[k] = v as String);
    } catch (_) {}
  }

  void _writeMap(String key, Map<String, String> m) => prefs.setString(key, jsonEncode(m));

  void setLang(String v) {
    lang = v;
    prefs.setString('lang', v);
    notifyListeners();
  }

  void setTheme(int v) {
    themeMode = v;
    prefs.setInt('theme', v);
    notifyListeners();
  }

  /// Settings per region and utility; electricity keeps the plain region id.
  static String key(String region, Utility u) => u == Utility.power ? region : '$region~water';

  String amountFor(Utility u) => u == Utility.power ? kwhText : waterText;
  String get amount => amountFor(utility);

  void setUtility(Utility u) {
    utility = u;
    prefs.setString('utility', u.name);
    notifyListeners();
  }

  void setAmount(Utility u, String v) {
    if (u == Utility.power) {
      setKwh(v);
    } else {
      waterText = v;
      prefs.setString('water_amount', v);
      notifyListeners();
    }
  }

  void setVatOn(String region, bool on) {
    if (on) {
      vatOn.add(region);
    } else {
      vatOn.remove(region);
    }
    prefs.setStringList('vat_on', vatOn.toList());
    notifyListeners();
  }

  void setRegion(String id) {
    regionId = id;
    prefs.setString('region', id);
    notifyListeners();
  }

  /// null = follow the tariff in force today.
  void setTariff(String region, String? tariffId) {
    if (tariffId == null) {
      tariffByRegion.remove(region);
    } else {
      tariffByRegion[region] = tariffId;
    }
    _writeMap('tariff_by_region', tariffByRegion);
    notifyListeners();
  }

  void setProfile(String region, String id) {
    profileByRegion[region] = id;
    _writeMap('profile_by_region', profileByRegion);
    notifyListeners();
  }

  void setFixed(String region, String id) {
    fixedByRegion[region] = id;
    _writeMap('fixed_by_region', fixedByRegion);
    notifyListeners();
  }

  void setKwh(String v) {
    kwhText = v;
    prefs.setString('kwh', v);
    notifyListeners();
  }

  void setDays(int v) {
    days = v.clamp(1, 120);
    prefs.setInt('days', days);
    notifyListeners();
  }

  void setOtherFees(double v) {
    otherFees = v < 0 ? 0 : v;
    prefs.setDouble('other', otherFees);
    notifyListeners();
  }

  void setCustomFixed(double? v) {
    customFixed = v;
    if (v == null) {
      prefs.remove('custom_fixed');
    } else {
      prefs.setDouble('custom_fixed', v);
    }
    notifyListeners();
  }

  double? surcharge(String tariffId, String id) => surcharges['$tariffId/$id'];

  void setSurcharge(String tariffId, String id, double? v) {
    if (v == null) {
      surcharges.remove('$tariffId/$id');
    } else {
      surcharges['$tariffId/$id'] = v;
    }
    prefs.setString('surcharges', jsonEncode(surcharges));
    notifyListeners();
  }

  void saveBill(SavedBill b) {
    history.insert(0, b);
    if (history.length > maxHistory) history.removeRange(maxHistory, history.length);
    _writeHistory();
    notifyListeners();
  }

  void removeBill(SavedBill b) {
    history.remove(b);
    _writeHistory();
    notifyListeners();
  }

  void _writeHistory() => prefs.setStringList('history', [for (final h in history) jsonEncode(h.toJson())]);

  void addAppliance(Appliance a) {
    appliances.add(a);
    _writeAppliances();
  }

  void updateAppliance(int i, Appliance a) {
    if (i < 0 || i >= appliances.length) return;
    appliances[i] = a;
    _writeAppliances();
  }

  void removeAppliance(int i) {
    if (i < 0 || i >= appliances.length) return;
    appliances.removeAt(i);
    _writeAppliances();
  }

  void _writeAppliances() {
    prefs.setStringList('appliances', [for (final a in appliances) jsonEncode(a.toJson())]);
    notifyListeners();
  }
}
