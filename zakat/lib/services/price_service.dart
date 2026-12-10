import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/countries.dart';

/// Spot gold and silver (USD per troy ounce) and USD exchange rates.
@immutable
class Quote {
  const Quote({required this.xau, required this.xag, required this.at, required this.fx, this.fxAt});

  final double xau;
  final double xag;
  final DateTime at;

  /// USD → currency, from open.er-api.com (pegged currencies use [pegs]).
  final Map<String, double> fx;
  final DateTime? fxAt;

  /// USD → [currency]: official peg first, then the daily rate (if not older than 7 days).
  double? rate(String currency) {
    final p = pegs[currency];
    if (p != null) return p;
    final t = fxAt;
    if (t == null || DateTime.now().difference(t) > const Duration(days: 7)) return null;
    return fx[currency];
  }

  Map<String, dynamic> toJson() => {
        'xau': xau,
        'xag': xag,
        'at': at.toIso8601String(),
        'fx': fx,
        'fxAt': fxAt?.toIso8601String(),
      };

  static Quote? fromJson(Map<String, dynamic>? j) {
    if (j == null) return null;
    final xau = j['xau'], xag = j['xag'];
    final at = DateTime.tryParse('${j['at']}');
    if (xau is! num || xag is! num || at == null) return null;
    return Quote(
      xau: xau.toDouble(),
      xag: xag.toDouble(),
      at: at,
      fx: rates(j['fx']),
      fxAt: DateTime.tryParse('${j['fxAt']}'),
    );
  }

  static Map<String, double> rates(Object? m) {
    final out = <String, double>{};
    if (m is Map) {
      m.forEach((k, v) {
        if (v is num && v > 0) out['$k'] = v.toDouble();
      });
    }
    return out;
  }
}

/// Fetches prices from gold-api.com (Swissquote as a backup) and open.er-api.com,
/// and keeps the last good quote for offline use.
class PriceService {
  PriceService(this._prefs, {http.Client? client}) : _http = client ?? http.Client();

  final SharedPreferences _prefs;
  final http.Client _http;
  static const _key = 'quote_v1';
  static const _headers = {'User-Agent': 'Mozilla/5.0 (Linux; Android 14) ZakatCalculator/1.0', 'Accept': 'application/json'};

  Quote? get cached {
    try {
      final s = _prefs.getString(_key);
      return s == null ? null : Quote.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _getJson(String url) async {
    for (var i = 1;; i++) {
      final r = await _http.get(Uri.parse(url), headers: _headers).timeout(const Duration(seconds: 12));
      if (r.statusCode == 200) {
        final j = jsonDecode(r.body);
        return j is Map<String, dynamic> ? j : {'list': j};
      }
      if (i >= 2 || !(r.statusCode == 429 || r.statusCode >= 500)) throw Exception('HTTP ${r.statusCode}');
      await Future<void>.delayed(const Duration(milliseconds: 1500));
    }
  }

  Future<double?> _spot(String metal) async {
    try {
      final j = await _getJson('https://api.gold-api.com/price/$metal');
      final v = j['price'];
      if (v is num && v > 0) return v.toDouble();
    } catch (e) {
      debugPrint('gold-api $metal: $e');
    }
    try {
      final j = await _getJson('https://forex-data-feed.swissquote.com/public-quotes/bboquotes/instrument/$metal/USD');
      final list = j['list'];
      if (list is List && list.isNotEmpty) {
        final p = ((list.first as Map)['spreadProfilePrices'] as List).first as Map;
        final bid = p['bid'], ask = p['ask'];
        if (bid is num && ask is num && bid > 0) return (bid + ask) / 2;
      }
    } catch (e) {
      debugPrint('swissquote $metal: $e');
    }
    return null;
  }

  /// Live quote; throws when gold or silver can't be fetched (the caller keeps the cached one).
  Future<Quote> fetch() async {
    final old = cached;
    final xau = await _spot('XAU');
    final xag = await _spot('XAG');
    if (xau == null || xau < 500 || xag == null || xag < 1) throw Exception('no live price');
    var fx = old?.fx ?? const <String, double>{};
    var fxAt = old?.fxAt;
    if (fxAt == null || DateTime.now().difference(fxAt) > const Duration(hours: 6)) {
      try {
        final j = await _getJson('https://open.er-api.com/v6/latest/USD');
        final r = Quote.rates(j['rates']);
        final t = j['time_last_update_unix'];
        if (r.isNotEmpty) {
          fx = r;
          fxAt = t is num ? DateTime.fromMillisecondsSinceEpoch(t.toInt() * 1000) : DateTime.now();
        }
      } catch (e) {
        debugPrint('fx: $e');
      }
    }
    final q = Quote(xau: xau, xag: xag, at: DateTime.now(), fx: fx, fxAt: fxAt);
    await _prefs.setString(_key, jsonEncode(q.toJson()));
    return q;
  }
}
