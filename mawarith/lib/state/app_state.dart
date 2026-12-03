import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/heirs.dart';

class Estate {
  final double total, funeral, debts, will;
  const Estate({this.total = 0, this.funeral = 0, this.debts = 0, this.will = 0});

  /// After funeral costs and debts, the bequest is capped at one third.
  double get afterDebts => (total - funeral - debts).clamp(0, double.infinity).toDouble();
  double get willApplied => will.clamp(0, afterDebts / 3).toDouble();
  bool get willCapped => will > afterDebts / 3 + 1e-9;
  double get net => afterDebts - willApplied;

  Map<String, dynamic> toJson() => {'t': total, 'f': funeral, 'd': debts, 'w': will};
  factory Estate.fromJson(Map<String, dynamic> j) => Estate(
        total: (j['t'] as num? ?? 0).toDouble(),
        funeral: (j['f'] as num? ?? 0).toDouble(),
        debts: (j['d'] as num? ?? 0).toDouble(),
        will: (j['w'] as num? ?? 0).toDouble(),
      );
}

class SavedCase {
  final DateTime at;
  final School school;
  final Gender gender;
  final Map<Heir, int> counts;
  final Estate estate;
  const SavedCase({required this.at, required this.school, required this.gender, required this.counts, required this.estate});

  Map<String, dynamic> toJson() => {
        'at': at.millisecondsSinceEpoch,
        's': school.name,
        'g': gender.name,
        'c': {for (final e in counts.entries) e.key.name: e.value},
        'e': estate.toJson(),
      };

  factory SavedCase.fromJson(Map<String, dynamic> j) => SavedCase(
        at: DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
        school: School.values.byName(j['s'] as String),
        gender: Gender.values.byName(j['g'] as String),
        counts: {
          for (final e in (j['c'] as Map<String, dynamic>).entries)
            if (Heir.values.any((h) => h.name == e.key)) Heir.values.byName(e.key): (e.value as num).toInt(),
        },
        estate: Estate.fromJson(j['e'] as Map<String, dynamic>? ?? const {}),
      );
}

/// Settings, the current problem and saved problems — on the device only.
class AppState extends ChangeNotifier {
  final SharedPreferences prefs;
  AppState(this.prefs, {String? defaultLang, School? defaultSchool}) {
    lang = prefs.getString('lang') ?? defaultLang ?? 'ar';
    themeMode = prefs.getInt('theme') ?? 0;
    final s = prefs.getString('school');
    school = s != null && School.values.any((x) => x.name == s) ? School.values.byName(s) : (defaultSchool ?? School.saudi);
    final g = prefs.getString('gender');
    gender = g == 'female' ? Gender.female : Gender.male;
    try {
      final c = jsonDecode(prefs.getString('counts') ?? '{}') as Map<String, dynamic>;
      for (final e in c.entries) {
        if (Heir.values.any((h) => h.name == e.key)) counts[Heir.values.byName(e.key)] = (e.value as num).toInt();
      }
      estate = Estate.fromJson(jsonDecode(prefs.getString('estate') ?? '{}') as Map<String, dynamic>);
    } catch (_) {}
    for (final s in prefs.getStringList('saved') ?? const <String>[]) {
      try {
        saved.add(SavedCase.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {}
    }
  }

  static const maxSaved = 50;

  String lang = 'ar';
  int themeMode = 0;
  School school = School.saudi;
  Gender gender = Gender.male;
  final Map<Heir, int> counts = {};
  Estate estate = const Estate();

  /// Bumped when the estate is replaced, so input fields reload.
  int estateRev = 0;
  final List<SavedCase> saved = [];

  /// Heirs that apply to the deceased's gender.
  Map<Heir, int> get heirs => {
        for (final e in counts.entries)
          if (e.value > 0 && e.key.allowedFor(gender)) e.key: e.value,
      };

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

  void setSchool(School s) {
    school = s;
    prefs.setString('school', s.name);
    notifyListeners();
  }

  void setGender(Gender g) {
    gender = g;
    prefs.setString('gender', g.name);
    notifyListeners();
  }

  int count(Heir h) => counts[h] ?? 0;

  void setCount(Heir h, int v) {
    final c = v.clamp(0, h.maxCount);
    if (c == 0) {
      counts.remove(h);
    } else {
      counts[h] = c;
    }
    _saveCounts();
  }

  void clear() {
    counts.clear();
    estate = const Estate();
    estateRev++;
    prefs.remove('estate');
    _saveCounts();
  }

  void _saveCounts() {
    prefs.setString('counts', jsonEncode({for (final e in counts.entries) e.key.name: e.value}));
    notifyListeners();
  }

  void setEstate(Estate e) {
    estate = e;
    prefs.setString('estate', jsonEncode(e.toJson()));
    notifyListeners();
  }

  void saveCase() {
    saved.insert(0, SavedCase(at: DateTime.now(), school: school, gender: gender, counts: heirs, estate: estate));
    if (saved.length > maxSaved) saved.removeRange(maxSaved, saved.length);
    _writeSaved();
  }

  void removeCase(SavedCase c) {
    saved.remove(c);
    _writeSaved();
  }

  void load(SavedCase c) {
    school = c.school;
    gender = c.gender;
    counts
      ..clear()
      ..addAll(c.counts);
    estate = c.estate;
    estateRev++;
    prefs.setString('school', school.name);
    prefs.setString('gender', gender.name);
    prefs.setString('estate', jsonEncode(estate.toJson()));
    _saveCounts();
  }

  void _writeSaved() {
    prefs.setStringList('saved', [for (final c in saved) jsonEncode(c.toJson())]);
    notifyListeners();
  }
}
