import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/eos_math.dart';

/// A saved calculation.
@immutable
class Saved {
  const Saved({
    required this.id,
    required this.country,
    required this.wage,
    required this.start,
    required this.end,
    required this.reason,
    required this.excluded,
    required this.leaveDays,
    required this.savedAt,
  });

  final int id;
  final Country country;
  final double wage;
  final DateTime start;
  final DateTime end;
  final Reason reason;
  final int excluded;
  final double leaveDays;
  final DateTime savedAt;

  Gratuity get gratuity =>
      calculate(country: country, wage: wage, start: start, end: end, reason: reason, excludedDays: excluded);
  double get leave => leavePay(wage, leaveDays, country: country);
  double get total => gratuity.amount + leave;

  Map<String, dynamic> toJson() => {
        'id': id,
        'country': country.name,
        'wage': wage,
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'reason': reason.name,
        'excluded': excluded,
        'leaveDays': leaveDays,
        'savedAt': savedAt.toIso8601String(),
      };

  static Saved? fromJson(Object? o) {
    if (o is! Map) return null;
    final start = DateTime.tryParse('${o['start']}');
    final end = DateTime.tryParse('${o['end']}');
    final wage = o['wage'];
    if (start == null || end == null || wage is! num) return null;
    return Saved(
      id: (o['id'] as num?)?.toInt() ?? 0,
      country: Country.values.firstWhere((c) => c.name == o['country'], orElse: () => Country.sa),
      wage: wage.toDouble(),
      start: start,
      end: end,
      reason: Reason.values.firstWhere((r) => r.name == o['reason'], orElse: () => Reason.employer),
      excluded: (o['excluded'] as num?)?.toInt() ?? 0,
      leaveDays: (o['leaveDays'] as num?)?.toDouble() ?? 0,
      savedAt: DateTime.tryParse('${o['savedAt']}') ?? end,
    );
  }
}

class AppState extends ChangeNotifier {
  AppState(this._prefs) {
    try {
      final raw = _prefs.getString(_histKey);
      if (raw != null) {
        _history = (jsonDecode(raw) as List).map(Saved.fromJson).whereType<Saved>().toList();
      }
    } catch (_) {
      _history = [];
    }
  }

  final SharedPreferences _prefs;
  static const _langKey = 'lang';
  static const _themeKey = 'theme';
  static const _countryKey = 'country';
  static const _histKey = 'history_v1';

  List<Saved> _history = [];
  List<Saved> get history => List.unmodifiable(_history);

  /// 'ar' or 'en'; first run follows the phone language.
  String get lang {
    final saved = _prefs.getString(_langKey);
    if (saved != null) return saved;
    return PlatformDispatcher.instance.locale.languageCode == 'ar' ? 'ar' : 'en';
  }

  bool get rtl => lang == 'ar';

  Future<void> setLang(String l) async {
    await _prefs.setString(_langKey, l);
    notifyListeners();
  }

  int get themeMode => _prefs.getInt(_themeKey) ?? 0;
  Future<void> setThemeMode(int m) async {
    await _prefs.setInt(_themeKey, m);
    notifyListeners();
  }

  /// Last chosen country; first run guesses from the phone region.
  Country get country {
    final c = _prefs.getString(_countryKey);
    if (c != null) return Country.values.firstWhere((x) => x.name == c, orElse: () => Country.sa);
    final region = (PlatformDispatcher.instance.locale.countryCode ?? '').toLowerCase();
    return Country.values.firstWhere((x) => x.name == region, orElse: () => Country.sa);
  }

  Future<void> setCountry(Country c) async {
    await _prefs.setString(_countryKey, c.name);
    notifyListeners();
  }

  Future<void> save(Saved s) async {
    final id = _history.fold<int>(0, (m, x) => x.id > m ? x.id : m) + 1;
    _history = [
      Saved(
        id: id,
        country: s.country,
        wage: s.wage,
        start: s.start,
        end: s.end,
        reason: s.reason,
        excluded: s.excluded,
        leaveDays: s.leaveDays,
        savedAt: DateTime.now(),
      ),
      ..._history,
    ];
    if (_history.length > 50) _history = _history.sublist(0, 50);
    await _persist();
  }

  Future<void> remove(int id) async {
    _history = _history.where((x) => x.id != id).toList();
    await _persist();
  }

  Future<void> _persist() async {
    await _prefs.setString(_histKey, jsonEncode(_history.map((e) => e.toJson()).toList()));
    notifyListeners();
  }
}
