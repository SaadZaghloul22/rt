import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/format.dart';
import '../data/countries.dart';
import '../data/currencies.dart';

/// Settings kept in shared preferences.
class AppState extends ChangeNotifier {
  final SharedPreferences prefs;
  AppState(this.prefs, {String defaultLang = 'ar', String? defaultCountry})
      : lang = prefs.getString('lang') ?? defaultLang,
        themeMode = prefs.getInt('theme') ?? 0,
        country = countryByCode(prefs.getString('country') ?? defaultCountry),
        shop = prefs.getString('shop') ?? '',
        shopInfo = prefs.getString('shop_info') ?? '',
        bulkText = prefs.getString('bulk_text') ?? '',
        template = prefs.getString('template') ?? '',
        _extras = prefs.getStringList('currencies') ?? const [],
        _pin = prefs.getString('pin') ?? '',
        alerts = prefs.getBool('alerts'),
        alertAt = prefs.getInt('alert_at') ?? 9 * 60,
        lastBackup = DateTime.tryParse(prefs.getString('backup_at') ?? '');

  String lang;
  int themeMode;
  Country country;
  String shop;

  /// Phone, address or anything else printed under the shop's name on invoices.
  String shopInfo;

  /// The last message written for all customers.
  String bulkText;

  /// The owner's own reminder text; empty means the default text of the current language.
  String template;
  DateTime? lastBackup;

  /// Alerts about payment days: null until the owner was asked.
  bool? alerts;

  /// When they come, in minutes after midnight.
  int alertAt;
  String _pin;
  List<String> _extras;

  bool get pinOn => _pin.isNotEmpty;

  String get symbol => country.symbol(lang);
  int get decimals => country.decimals;

  /// Other currencies the owner offers when recording an amount ('' is always the shop's own).
  List<String> get extras => [
        for (final c in _extras)
          if (c != country.currency) c,
      ];

  String symbolOf(String currency) => currency.isEmpty ? symbol : currencyOf(currency).symbol(lang);
  int decimalsOf(String currency) => currency.isEmpty ? decimals : currencyOf(currency).decimals;
  String amount(int milli, [String currency = '']) =>
      money(milli, symbol: symbolOf(currency), lang: lang, decimals: decimalsOf(currency));

  Future<void> addExtras(Iterable<String> codes) => _setExtras({..._extras, ...codes.where((c) => c.isNotEmpty)}.toList());

  /// Only takes the currency off the list; amounts recorded in it stay.
  Future<void> removeExtra(String code) => _setExtras([
        for (final c in _extras)
          if (c != code) c,
      ]);

  Future<void> _setExtras(List<String> v) async {
    _extras = v;
    await prefs.setStringList('currencies', v);
    notifyListeners();
  }

  Future<void> setLang(String v) async {
    lang = v;
    await prefs.setString('lang', v);
    notifyListeners();
  }

  Future<void> setTheme(int v) async {
    themeMode = v;
    await prefs.setInt('theme', v);
    notifyListeners();
  }

  Future<void> setCountry(String code) async {
    country = countryByCode(code);
    await prefs.setString('country', country.code);
    notifyListeners();
  }

  Future<void> setShop(String v) async {
    shop = v.trim();
    await prefs.setString('shop', shop);
    notifyListeners();
  }

  Future<void> setShopInfo(String v) async {
    shopInfo = v.trim();
    await prefs.setString('shop_info', shopInfo);
    notifyListeners();
  }

  Future<void> setBulkText(String v) async {
    bulkText = v;
    await prefs.setString('bulk_text', v);
  }

  Future<void> setTemplate(String v) async {
    template = v.trim();
    await prefs.setString('template', template);
    notifyListeners();
  }

  Future<void> setAlerts(bool v) async {
    alerts = v;
    await prefs.setBool('alerts', v);
    notifyListeners();
  }

  Future<void> setAlertAt(int minutes) async {
    alertAt = minutes;
    await prefs.setInt('alert_at', minutes);
    notifyListeners();
  }

  Future<void> markBackup([DateTime? at]) async {
    lastBackup = at ?? DateTime.now();
    await prefs.setString('backup_at', lastBackup!.toIso8601String());
    notifyListeners();
  }

  static String hashPin(String pin, String salt) => sha256.convert(utf8.encode('$salt:$pin')).toString();

  Future<void> setPin(String? pin) async {
    if (pin == null || pin.isEmpty) {
      _pin = '';
      await prefs.remove('pin');
    } else {
      final r = Random.secure();
      final salt = base64Url.encode(List<int>.generate(12, (_) => r.nextInt(256)));
      _pin = '$salt\$${hashPin(pin, salt)}';
      await prefs.setString('pin', _pin);
    }
    notifyListeners();
  }

  bool checkPin(String pin) {
    final i = _pin.indexOf('\$');
    if (i < 0) return false;
    return hashPin(pin, _pin.substring(0, i)) == _pin.substring(i + 1);
  }

  /// Days since the last backup, or null when there never was one.
  int? backupAge([DateTime? now]) => lastBackup == null ? null : (now ?? DateTime.now()).difference(lastBackup!).inDays;
}
