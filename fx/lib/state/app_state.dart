import 'dart:async';
import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/currencies.dart';

/// Latest rates (units per 1 USD) with their update time.
@immutable
class Rates {
  const Rates(this.values, this.updatedAt, this.fetchedAt);
  final Map<String, double> values;
  final DateTime updatedAt;
  final DateTime fetchedAt;

  Map<String, dynamic> toJson() =>
      {'v': values, 'u': updatedAt.toIso8601String(), 'f': fetchedAt.toIso8601String()};

  static Rates? fromJson(Object? o) {
    if (o is! Map) return null;
    final u = DateTime.tryParse('${o['u']}');
    final v = o['v'];
    if (u == null || v is! Map) return null;
    final m = <String, double>{};
    v.forEach((k, x) {
      if (x is num && x > 0) m['$k'] = x.toDouble();
    });
    if (m.isEmpty) return null;
    return Rates(m, u, DateTime.tryParse('${o['f']}') ?? u);
  }
}

/// One day of history (units per USD) for the trend chart.
class Day {
  const Day(this.day, this.fx);
  final DateTime day;
  final Map<String, double> fx;
}

class RatesService {
  RatesService(this.prefs, {http.Client? client}) : _http = client ?? http.Client();
  final SharedPreferences prefs;
  final http.Client _http;
  static const _key = 'rates_v1';
  static const _histKey = 'hist_v1';
  static const _histAtKey = 'hist_at_v1';
  static const ratesUrl = 'https://open.er-api.com/v6/latest/USD';
  static const historyUrl =
      'https://raw.githubusercontent.com/mahmoedrabso8-png/gold-site/main/data/gold-history.json';
  static const _headers = {'User-Agent': 'Mozilla/5.0 (Linux; Android 14) CurrencyConverter/1.0', 'Accept': 'application/json'};

  Rates? get cached {
    try {
      final s = prefs.getString(_key);
      return s == null ? null : Rates.fromJson(jsonDecode(s));
    } catch (_) {
      return null;
    }
  }

  Future<Rates> fetch() async {
    Object? err;
    for (var i = 1; i <= 3; i++) {
      try {
        final r = await _http.get(Uri.parse(ratesUrl), headers: _headers).timeout(const Duration(seconds: 12));
        if (r.statusCode == 200) {
          final j = jsonDecode(r.body) as Map<String, dynamic>;
          final t = j['time_last_update_unix'];
          final rates = Rates.fromJson({
            'v': j['rates'],
            'u': t is num ? DateTime.fromMillisecondsSinceEpoch(t.toInt() * 1000).toIso8601String() : DateTime.now().toIso8601String(),
            'f': DateTime.now().toIso8601String(),
          });
          if (rates == null) throw Exception('empty rates');
          await prefs.setString(_key, jsonEncode(rates.toJson()));
          return rates;
        }
        err = Exception('HTTP ${r.statusCode}');
        if (r.statusCode != 429 && r.statusCode < 500) break;
      } catch (e) {
        err = e;
      }
      await Future<void>.delayed(Duration(milliseconds: 1200 * i * i));
    }
    throw err ?? Exception('rates unavailable');
  }

  static List<Day> parseHistory(String body) {
    final j = jsonDecode(body);
    final rows = j is Map ? j['rows'] : null;
    final out = <Day>[];
    if (rows is List) {
      for (final r in rows) {
        if (r is! Map) continue;
        final d = DateTime.tryParse('${r['day']}');
        final fx = r['fx'];
        if (d == null || fx is! Map) continue;
        final m = <String, double>{};
        fx.forEach((k, v) {
          if (v is num && v > 0) m['$k'] = v.toDouble();
        });
        out.add(Day(d, m));
      }
    }
    out.sort((a, b) => a.day.compareTo(b.day));
    return out;
  }

  /// Daily history (cached 12 h). Empty when unavailable.
  Future<List<Day>> history() async {
    final raw = prefs.getString(_histKey);
    final at = DateTime.tryParse(prefs.getString(_histAtKey) ?? '');
    if (raw != null && at != null && DateTime.now().difference(at) < const Duration(hours: 12)) {
      return compute(parseHistory, raw);
    }
    try {
      final r = await _http.get(Uri.parse(historyUrl), headers: _headers).timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
      final list = await compute(parseHistory, r.body);
      if (list.isNotEmpty) {
        await prefs.setString(_histKey, r.body);
        await prefs.setString(_histAtKey, DateTime.now().toIso8601String());
      }
      return list;
    } catch (e) {
      debugPrint('history: $e');
      return raw == null ? const [] : compute(parseHistory, raw);
    }
  }
}

class AppState extends ChangeNotifier {
  AppState(this._prefs, this.service) : _rates = service.cached {
    _favorites = _prefs.getStringList(_favKey) ?? List.of(defaultFavorites);
  }

  final SharedPreferences _prefs;
  final RatesService service;
  static const _langKey = 'lang';
  static const _themeKey = 'theme';
  static const _favKey = 'favorites';
  static const _fromKey = 'from';
  static const _toKey = 'to';

  Rates? _rates;
  List<Day> _history = const [];
  bool _loading = false;
  String? _errorKey;
  late List<String> _favorites;
  bool _disposed = false;
  bool autoRefresh = true;

  Rates? get rates => _rates;
  List<Day> get history => _history;
  bool get loading => _loading;
  String? get errorKey => _errorKey;
  List<String> get favorites => List.unmodifiable(_favorites);

  /// All codes available in the feed, known currencies first.
  List<String> get codes {
    final r = _rates?.values.keys.toSet() ?? {for (final c in currencies) c.code};
    final known = currencies.map((c) => c.code).where(r.contains).toList();
    final rest = r.where((c) => !known.contains(c)).toList()..sort();
    return [...known, ...rest];
  }

  String get lang {
    final s = _prefs.getString(_langKey);
    if (s != null) return s;
    return PlatformDispatcher.instance.locale.languageCode == 'ar' ? 'ar' : 'en';
  }

  Future<void> setLang(String l) async {
    await _prefs.setString(_langKey, l);
    notifyListeners();
  }

  int get themeMode => _prefs.getInt(_themeKey) ?? 0;
  Future<void> setThemeMode(int m) async {
    await _prefs.setInt(_themeKey, m);
    notifyListeners();
  }

  String get from => _prefs.getString(_fromKey) ?? _guessHome();
  String get to => _prefs.getString(_toKey) ?? (from == 'EGP' ? 'SAR' : 'EGP');

  String _guessHome() => switch (PlatformDispatcher.instance.locale.countryCode) {
        'AE' => 'AED',
        'KW' => 'KWD',
        'QA' => 'QAR',
        'OM' => 'OMR',
        'BH' => 'BHD',
        'EG' => 'EGP',
        _ => 'SAR',
      };

  Future<void> setPair(String f, String t) async {
    await _prefs.setString(_fromKey, f);
    await _prefs.setString(_toKey, t);
    notifyListeners();
  }

  bool isFavorite(String c) => _favorites.contains(c);
  Future<void> toggleFavorite(String c) async {
    _favorites = isFavorite(c) ? (_favorites..remove(c)) : [..._favorites, c];
    await _prefs.setStringList(_favKey, _favorites);
    notifyListeners();
  }

  Future<void> refresh() async {
    if (_loading) return;
    _loading = true;
    notifyListeners();
    try {
      _rates = await service.fetch();
      _errorKey = null;
    } catch (e) {
      debugPrint('refresh: $e');
      _errorKey = _rates == null ? 'err_no_rates' : 'err_offline';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadHistory() async {
    final h = await service.history();
    if (h.isNotEmpty) {
      _history = h;
      notifyListeners();
    }
  }

  /// Refresh at start (rates are daily, so once per open is enough; cache covers offline).
  void start() {
    if (!autoRefresh) return;
    final r = _rates;
    if (r == null || DateTime.now().difference(r.fetchedAt) > const Duration(hours: 1)) unawaited(refresh());
    unawaited(loadHistory());
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
