import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Settings, saved decorations and recent inputs — on the device only.
class AppState extends ChangeNotifier {
  final SharedPreferences prefs;
  AppState(this.prefs, {String? defaultLang}) {
    lang = prefs.getString('lang') ?? defaultLang ?? 'ar';
    themeMode = prefs.getInt('theme') ?? 0;
    favorites.addAll(prefs.getStringList('fav') ?? const []);
    recent.addAll(prefs.getStringList('recent') ?? const []);
    copies = prefs.getInt('copies') ?? 0;
    tipAnywhere = prefs.getBool('tip_anywhere') ?? true;
  }

  /// Whether to show the "style text in any app" tip on the decorate screen.
  bool tipAnywhere = true;

  void hideTipAnywhere() {
    tipAnywhere = false;
    prefs.setBool('tip_anywhere', false);
    notifyListeners();
  }

  static const maxRecent = 8;
  static const maxFavorites = 300;

  String lang = 'ar';
  int themeMode = 0;
  int copies = 0;
  final List<String> favorites = [];
  final List<String> recent = [];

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

  bool isFavorite(String s) => favorites.contains(s);

  void toggleFavorite(String s) {
    if (!favorites.remove(s)) {
      favorites.insert(0, s);
      if (favorites.length > maxFavorites) favorites.removeLast();
    }
    prefs.setStringList('fav', favorites);
    notifyListeners();
  }

  void addRecent(String q) {
    final t = q.trim();
    if (t.isEmpty) return;
    recent.remove(t);
    recent.insert(0, t);
    if (recent.length > maxRecent) recent.removeRange(maxRecent, recent.length);
    prefs.setStringList('recent', recent);
    notifyListeners();
  }

  /// Counts copies; returns the new total (used to time the review prompt).
  int countCopy() {
    copies++;
    prefs.setInt('copies', copies);
    return copies;
  }
}
