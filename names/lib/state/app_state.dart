import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/names.dart';

/// Settings, favourites, recent searches and AI look-ups — on the device only.
class AppState extends ChangeNotifier {
  final SharedPreferences prefs;
  AppState(this.prefs, {String? defaultLang}) {
    lang = prefs.getString('lang') ?? defaultLang ?? 'ar';
    themeMode = prefs.getInt('theme') ?? 0;
    favorites.addAll(prefs.getStringList('fav') ?? const []);
    recent.addAll(prefs.getStringList('recent') ?? const []);
    for (final s in prefs.getStringList('ai_names') ?? const <String>[]) {
      try {
        final n = NameEntry.fromJson(jsonDecode(s) as Map<String, dynamic>, fromAi: true);
        aiNames[n.key] = n;
      } catch (_) {}
    }
  }

  static const maxRecent = 10;
  static const maxAi = 200;

  String lang = 'ar';
  int themeMode = 0;
  final List<String> favorites = [];
  final List<String> recent = [];
  final Map<String, NameEntry> aiNames = {};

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

  bool isFavorite(String name) => favorites.contains(name);

  void toggleFavorite(String name) {
    if (!favorites.remove(name)) favorites.insert(0, name);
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

  void clearRecent() {
    recent.clear();
    prefs.remove('recent');
    notifyListeners();
  }

  /// Keeps a name explained by the AI so it opens instantly next time.
  void rememberAi(NameEntry n) {
    aiNames.remove(n.key);
    aiNames[n.key] = n;
    while (aiNames.length > maxAi) {
      aiNames.remove(aiNames.keys.first);
    }
    prefs.setStringList('ai_names', [for (final x in aiNames.values) jsonEncode(x.toJson())]);
    notifyListeners();
  }
}
