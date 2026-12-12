import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/cv.dart';
import '../data/job.dart';
import '../services/career_ai.dart';

/// Everything the user keeps: settings, the CV, saved jobs and the last AI
/// search plan. Stored on the device only (shared preferences).
class AppState extends ChangeNotifier {
  final SharedPreferences prefs;

  AppState(this.prefs) {
    _load();
  }

  String lang = 'ar';
  int themeMode = 0;
  String country = 'SA';

  /// Country shown in the jobs tab (ISO code or REMOTE).
  String jobsCountry = 'SA';
  String target = '';
  Cv cv = Cv();
  Cv? _undo;
  final List<Job> saved = [];
  SearchPlan? plan;
  String planFor = '';

  void _load() {
    lang = prefs.getString('lang') ?? 'ar';
    themeMode = prefs.getInt('theme') ?? 0;
    country = prefs.getString('country') ?? 'SA';
    jobsCountry = prefs.getString('jobs_country') ?? country;
    target = prefs.getString('target') ?? '';
    final c = prefs.getString('cv');
    if (c != null) {
      try {
        cv = Cv.fromJson(jsonDecode(c) as Map<String, dynamic>);
      } catch (_) {}
    } else {
      cv = Cv(lang: lang);
    }
    final s = prefs.getStringList('saved') ?? const [];
    for (final x in s) {
      try {
        saved.add(Job.fromJson(jsonDecode(x) as Map<String, dynamic>));
      } catch (_) {}
    }
    final p = prefs.getString('plan');
    if (p != null) {
      try {
        final j = jsonDecode(p) as Map<String, dynamic>;
        planFor = '${j['for'] ?? ''}';
        plan = SearchPlan(
          titlesAr: List<String>.from(j['ar'] ?? const []),
          titlesEn: List<String>.from(j['en'] ?? const []),
          keywords: List<String>.from(j['kw'] ?? const []),
          tips: List<String>.from(j['tips'] ?? const []),
        );
      } catch (_) {}
    }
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

  void setCountry(String v) {
    country = v;
    prefs.setString('country', v);
    notifyListeners();
  }

  void setJobsCountry(String v) {
    jobsCountry = v;
    prefs.setString('jobs_country', v);
    notifyListeners();
  }

  void setTarget(String v) {
    target = v;
    prefs.setString('target', v);
    notifyListeners();
  }

  /// Persist after an edit made in place on [cv].
  void saveCv({bool notify = true}) {
    prefs.setString('cv', jsonEncode(cv.toJson()));
    if (notify) notifyListeners();
  }

  /// Replace the whole CV (AI translation, reset) keeping one step of undo.
  void replaceCv(Cv next) {
    _undo = cv.copy();
    cv = next;
    saveCv();
  }

  bool get canUndo => _undo != null;

  void undoCv() {
    if (_undo == null) return;
    cv = _undo!;
    _undo = null;
    saveCv();
  }

  bool isSaved(Job j) => saved.any((s) => s.id == j.id);

  void toggleSaved(Job j) {
    final i = saved.indexWhere((s) => s.id == j.id);
    if (i >= 0) {
      saved.removeAt(i);
    } else {
      saved.insert(0, j);
    }
    prefs.setStringList('saved', saved.map((s) => jsonEncode(s.toJson())).toList());
    notifyListeners();
  }

  /// Replaces a saved job with a fuller copy (same id), e.g. after its description loads.
  void updateSaved(Job j) {
    final i = saved.indexWhere((s) => s.id == j.id);
    if (i < 0) return;
    saved[i] = j;
    prefs.setStringList('saved', saved.map((s) => jsonEncode(s.toJson())).toList());
  }

  void setPlan(SearchPlan p, String forTarget) {
    plan = p;
    planFor = forTarget;
    prefs.setString(
        'plan', jsonEncode({'for': forTarget, 'ar': p.titlesAr, 'en': p.titlesEn, 'kw': p.keywords, 'tips': p.tips}));
    notifyListeners();
  }
}
