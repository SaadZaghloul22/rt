import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../quiz/question.dart';

class KindStat {
  int tried, right;
  KindStat([this.tried = 0, this.right = 0]);
  double get rate => tried == 0 ? 0 : right / tried;
}

/// Settings, progress and saved mistakes — on the device only.
class AppState extends ChangeNotifier {
  final SharedPreferences prefs;
  final DateTime Function() now;
  AppState(this.prefs, {String? defaultLang, DateTime Function()? clock}) : now = clock ?? DateTime.now {
    lang = prefs.getString('lang') ?? defaultLang ?? 'ar';
    themeMode = prefs.getInt('theme') ?? 0;
    arabicDigits = prefs.getBool('arabic_digits') ?? false;
    dailyGoal = prefs.getInt('goal') ?? 20;
    try {
      final m = jsonDecode(prefs.getString('stats') ?? '{}') as Map<String, dynamic>;
      m.forEach((k, v) => stats[k] = KindStat((v[0] as num).toInt(), (v[1] as num).toInt()));
    } catch (_) {}
    for (final s in prefs.getStringList('mistakes') ?? const <String>[]) {
      try {
        mistakes.add(Question.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {}
    }
    days.addAll(prefs.getStringList('days') ?? const []);
    todayCount = prefs.getString('today') == _day(now()) ? (prefs.getInt('today_count') ?? 0) : 0;
    bestTest = prefs.getInt('best_test') ?? 0;
    reminderOn = prefs.getBool('reminder') ?? false;
    reminderHour = prefs.getInt('reminder_h') ?? 20;
    reminderMinute = prefs.getInt('reminder_m') ?? 0;
  }

  bool reminderOn = false;
  int reminderHour = 20, reminderMinute = 0;

  void setReminder(bool on, {int? hour, int? minute}) {
    reminderOn = on;
    if (hour != null) reminderHour = hour;
    if (minute != null) reminderMinute = minute;
    prefs.setBool('reminder', on);
    prefs.setInt('reminder_h', reminderHour);
    prefs.setInt('reminder_m', reminderMinute);
    notifyListeners();
  }

  static const maxMistakes = 100;

  String lang = 'ar';
  int themeMode = 0;
  bool arabicDigits = false;
  int dailyGoal = 20;
  int todayCount = 0;
  int bestTest = 0;
  final Map<String, KindStat> stats = {};
  final List<Question> mistakes = [];

  /// Days (yyyy-mm-dd) with at least one answer.
  final Set<String> days = {};

  static String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  int get totalTried => stats.values.fold(0, (a, s) => a + s.tried);
  int get totalRight => stats.values.fold(0, (a, s) => a + s.right);

  /// Consecutive days up to today (or yesterday, if not yet practised today).
  int get streak {
    var d = now();
    if (!days.contains(_day(d))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (days.contains(_day(d))) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  KindStat stat(String kind) => stats[kind] ?? KindStat();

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

  void setArabicDigits(bool v) {
    arabicDigits = v;
    prefs.setBool('arabic_digits', v);
    notifyListeners();
  }

  void setGoal(int v) {
    dailyGoal = v;
    prefs.setInt('goal', v);
    notifyListeners();
  }

  void record(Question q, bool right) {
    final s = stats.putIfAbsent(q.kind, KindStat.new);
    s.tried++;
    if (right) s.right++;
    prefs.setString('stats', jsonEncode({for (final e in stats.entries) e.key: [e.value.tried, e.value.right]}));

    final today = _day(now());
    if (days.add(today)) prefs.setStringList('days', days.toList());
    if (prefs.getString('today') != today) {
      todayCount = 0;
      prefs.setString('today', today);
    }
    todayCount++;
    prefs.setInt('today_count', todayCount);

    if (!right) {
      mistakes.removeWhere((m) => m.text == q.text && m.figure == q.figure);
      mistakes.insert(0, q);
      if (mistakes.length > maxMistakes) mistakes.removeRange(maxMistakes, mistakes.length);
      _writeMistakes();
    }
    notifyListeners();
  }

  void resolveMistake(Question q) {
    mistakes.removeWhere((m) => m.text == q.text && m.figure == q.figure);
    _writeMistakes();
    notifyListeners();
  }

  void clearMistakes() {
    mistakes.clear();
    _writeMistakes();
    notifyListeners();
  }

  void testDone(int percent) {
    if (percent > bestTest) {
      bestTest = percent;
      prefs.setInt('best_test', percent);
      notifyListeners();
    }
  }

  void resetProgress() {
    stats.clear();
    days.clear();
    todayCount = 0;
    bestTest = 0;
    for (final k in ['stats', 'days', 'today', 'today_count', 'best_test']) {
      prefs.remove(k);
    }
    clearMistakes();
  }

  void _writeMistakes() => prefs.setStringList('mistakes', [for (final m in mistakes) jsonEncode(m.toJson())]);
}
