import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/countries.dart';

/// Settings kept in shared preferences.
class AppState extends ChangeNotifier {
  final SharedPreferences prefs;
  AppState(this.prefs, {String defaultLang = 'ar', String? defaultCountry})
      : lang = prefs.getString('lang') ?? defaultLang,
        themeMode = prefs.getInt('theme') ?? 0,
        country = countryByCode(prefs.getString('country') ?? defaultCountry),
        shop = prefs.getString('shop') ?? '',
        template = prefs.getString('template') ?? '',
        _pin = prefs.getString('pin') ?? '',
        lastBackup = DateTime.tryParse(prefs.getString('backup_at') ?? '');

  String lang;
  int themeMode;
  Country country;
  String shop;

  /// The owner's own reminder text; empty means the default text of the current language.
  String template;
  DateTime? lastBackup;
  String _pin;

  bool get pinOn => _pin.isNotEmpty;

  String get symbol => country.symbol(lang);
  int get decimals => country.decimals;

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

  Future<void> setTemplate(String v) async {
    template = v.trim();
    await prefs.setString('template', template);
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
