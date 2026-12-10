import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/names.dart';

/// Settings, favorites, memorized names and quiz scores — on the device only.
class AppState extends ChangeNotifier {
  AppState(this.prefs, this.names, {String? defaultLang}) {
    final l = prefs.getString('lang');
    lang = appLangs.contains(l) ? l! : (appLangs.contains(defaultLang) ? defaultLang! : 'en');
    themeMode = (prefs.getInt('theme') ?? 0).clamp(0, 2);
    favorites.addAll(_ints('fav'));
    learned.addAll(_ints('learned'));
    best = (prefs.getInt('best') ?? 0).clamp(0, quizLength);
    reminderOn = prefs.getBool('rem_on') ?? false;
    remHour = (prefs.getInt('rem_h') ?? 8).clamp(0, 23);
    remMinute = (prefs.getInt('rem_min') ?? 0).clamp(0, 59);
    quizFavorites = prefs.getBool('quiz_fav') ?? false;
  }

  static const quizLength = 10;

  final SharedPreferences prefs;
  final List<Name> names;

  late String lang;
  late int themeMode;
  final favorites = <int>{};
  final learned = <int>{};
  late int best;
  late bool reminderOn;
  late int remHour, remMinute;
  late bool quizFavorites;

  Set<int> _ints(String key) => {
        for (final s in prefs.getStringList(key) ?? const <String>[])
          if (int.tryParse(s) case final v? when v >= 1 && v <= 99) v,
      };

  void _saveInts(String key, Set<int> v) => prefs.setStringList(key, [for (final x in v.toList()..sort()) '$x']);

  Name byNumber(int n) => names[(n - 1).clamp(0, names.length - 1)];

  Name get today => names[nameOfDayIndex(DateTime.now())];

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

  bool isFavorite(int n) => favorites.contains(n);

  void toggleFavorite(int n) {
    if (!favorites.remove(n)) favorites.add(n);
    _saveInts('fav', favorites);
    notifyListeners();
  }

  bool isLearned(int n) => learned.contains(n);

  void toggleLearned(int n) {
    if (!learned.remove(n)) learned.add(n);
    _saveInts('learned', learned);
    notifyListeners();
  }

  void clearLearned() {
    learned.clear();
    _saveInts('learned', learned);
    notifyListeners();
  }

  /// Saves the score if it is the best so far; returns true when it is.
  bool recordScore(int score) {
    if (score <= best) return false;
    best = score.clamp(0, quizLength);
    prefs.setInt('best', best);
    notifyListeners();
    return true;
  }

  void setQuizFavorites(bool v) {
    quizFavorites = v;
    prefs.setBool('quiz_fav', v);
    notifyListeners();
  }

  void setReminder({required bool on, int? hour, int? minute}) {
    reminderOn = on;
    if (hour != null) remHour = hour.clamp(0, 23);
    if (minute != null) remMinute = minute.clamp(0, 59);
    prefs.setBool('rem_on', on);
    prefs.setInt('rem_h', remHour);
    prefs.setInt('rem_min', remMinute);
    notifyListeners();
  }
}
