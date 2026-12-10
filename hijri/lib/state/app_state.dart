import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const appLangs = ['ar', 'en', 'ur', 'id', 'tr', 'fr'];

/// Settings and the saved date of birth — on the device only.
class AppState extends ChangeNotifier {
  AppState(this.prefs, {String? defaultLang}) {
    final l = prefs.getString('lang');
    lang = appLangs.contains(l) ? l! : (appLangs.contains(defaultLang) ? defaultLang! : 'en');
    themeMode = (prefs.getInt('theme') ?? 0).clamp(0, 2);
    final b = DateTime.tryParse(prefs.getString('birth') ?? '');
    birth = b == null ? null : DateTime(b.year, b.month, b.day);
    birthHijri = prefs.getBool('birth_h') ?? false;
  }

  final SharedPreferences prefs;
  late String lang;
  late int themeMode;

  /// Date of birth (Gregorian), and whether it was entered as a hijri date.
  DateTime? birth;
  late bool birthHijri;

  void setLang(String v) {
    if (!appLangs.contains(v)) return;
    lang = v;
    prefs.setString('lang', v);
    notifyListeners();
  }

  void setTheme(int v) {
    themeMode = v.clamp(0, 2);
    prefs.setInt('theme', themeMode);
    notifyListeners();
  }

  void setBirth(DateTime d, {required bool hijri}) {
    birth = DateTime(d.year, d.month, d.day);
    birthHijri = hijri;
    prefs.setString('birth', '${birth!.year.toString().padLeft(4, '0')}-${birth!.month.toString().padLeft(2, '0')}-${birth!.day.toString().padLeft(2, '0')}');
    prefs.setBool('birth_h', hijri);
    notifyListeners();
  }

  void setBirthMode(bool hijri) {
    birthHijri = hijri;
    prefs.setBool('birth_h', hijri);
    notifyListeners();
  }
}
