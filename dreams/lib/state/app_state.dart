import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/interpreter.dart';

/// Who is dreaming: classical readings differ for a man, a woman, a married or
/// a pregnant woman, so the user may say (optional, kept on the device).
class Profile {
  /// 'm', 'f' or '' (not said)
  final String gender;

  /// 'single', 'married', 'pregnant' or '' (not said)
  final String status;
  const Profile({this.gender = '', this.status = ''});

  Map<String, dynamic> toJson() => {'g': gender, 's': status};
  factory Profile.fromJson(Map<String, dynamic> j) => Profile(gender: '${j['g'] ?? ''}', status: '${j['s'] ?? ''}');
}

/// A dream the user wrote down, with the symbols found and the reading, if any.
class DreamRecord {
  final int id;
  final DateTime at;
  final String text;
  final List<String> symbols;
  final DreamReading? reading;

  const DreamRecord({required this.id, required this.at, required this.text, this.symbols = const [], this.reading});

  DreamRecord withReading(DreamReading? r) => DreamRecord(id: id, at: at, text: text, symbols: symbols, reading: r);

  Map<String, dynamic> toJson() => {
        'id': id,
        'at': at.toIso8601String(),
        'text': text,
        'sym': symbols,
        if (reading != null) 'r': reading!.toJson(),
      };

  factory DreamRecord.fromJson(Map<String, dynamic> j) => DreamRecord(
        id: (j['id'] as num).toInt(),
        at: DateTime.tryParse('${j['at']}') ?? DateTime.now(),
        text: '${j['text'] ?? ''}',
        symbols: List<String>.from(j['sym'] ?? const []),
        reading: j['r'] is Map ? DreamReading.fromJson(Map<String, dynamic>.from(j['r'] as Map)) : null,
      );
}

/// Settings, favourites, recent searches and the dream journal — all on the device.
class AppState extends ChangeNotifier {
  final SharedPreferences prefs;
  AppState(this.prefs, {String? defaultLang}) {
    _load(defaultLang);
  }

  static const maxJournal = 300;
  static const maxRecent = 8;

  String lang = 'ar';
  int themeMode = 0;
  Profile profile = const Profile();
  final List<String> favorites = [];
  final List<String> recent = [];
  final List<DreamRecord> journal = [];

  void _load(String? defaultLang) {
    lang = prefs.getString('lang') ?? defaultLang ?? 'ar';
    themeMode = prefs.getInt('theme') ?? 0;
    try {
      final p = prefs.getString('profile');
      if (p != null) profile = Profile.fromJson(jsonDecode(p) as Map<String, dynamic>);
    } catch (_) {}
    favorites.addAll(prefs.getStringList('fav') ?? const []);
    recent.addAll(prefs.getStringList('recent') ?? const []);
    for (final s in prefs.getStringList('journal') ?? const <String>[]) {
      try {
        journal.add(DreamRecord.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {}
    }
    journal.sort((a, b) => b.at.compareTo(a.at));
  }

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

  void setProfile(Profile p) {
    profile = p;
    prefs.setString('profile', jsonEncode(p.toJson()));
    notifyListeners();
  }

  bool isFavorite(String ref) => favorites.contains(ref);

  void toggleFavorite(String ref) {
    if (!favorites.remove(ref)) favorites.insert(0, ref);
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

  /// Saves a new dream or replaces one with the same id; newest first.
  void saveDream(DreamRecord r) {
    journal.removeWhere((x) => x.id == r.id);
    journal.insert(0, r);
    journal.sort((a, b) => b.at.compareTo(a.at));
    if (journal.length > maxJournal) journal.removeRange(maxJournal, journal.length);
    _persistJournal();
    notifyListeners();
  }

  void deleteDream(int id) {
    journal.removeWhere((x) => x.id == id);
    _persistJournal();
    notifyListeners();
  }

  void _persistJournal() => prefs.setStringList('journal', [for (final r in journal) jsonEncode(r.toJson())]);
}
