import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ear/ear.dart';
import '../ear/match.dart';
import '../l10n/strings.dart';
import '../quran/quran.dart';
import 'memory.dart';

/// Settings and progress. Everything stays on the phone.
class AppState extends ChangeNotifier {
  AppState({required this.prefs, required this.quran, required this.memory, required this.ear, required this.vocab, String? defaultLang, DateTime Function()? now})
      : _now = now ?? DateTime.now {
    final l = prefs.getString('lang');
    lang = appLangs.contains(l) ? l! : (appLangs.contains(defaultLang) ? defaultLang! : 'en');
    themeMode = (prefs.getInt('theme') ?? 0).clamp(0, 2);
    size = (prefs.getDouble('size') ?? 28).clamp(22, 40);
    hide = prefs.getBool('hide') ?? true;
    reminderOn = prefs.getBool('rem_on') ?? false;
    remHour = (prefs.getInt('rem_h') ?? 20).clamp(0, 23);
    remMinute = (prefs.getInt('rem_min') ?? 0).clamp(0, 59);
    lastRange = Range.read(prefs.getString('last'), quran);
    delay = prefs.getDouble('delay');
  }

  /// The longest passage for one recitation, in words (about four pages).
  static const mostWords = 500;

  final SharedPreferences prefs;
  final Quran quran;
  final Memory memory;
  final Ear ear;
  final List<String> vocab;
  final DateTime Function() _now;

  late String lang;
  late int themeMode;
  late double size;
  late bool hide, reminderOn;
  late int remHour, remMinute;
  Range? lastRange;

  /// Seconds from the end of a word to its appearing, measured on this phone in the last recitation.
  double? delay;

  int get today => dayOf(_now());

  String suraName(int s) => lang == 'ar' ? quran.sura(s).ar : quran.sura(s).en;
  String rangeText(Range r) => tx(lang, r.from == r.to ? 'range1' : 'range', {'s': suraName(r.s), 'a': r.from, 'b': r.to});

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

  void setSize(double v) {
    size = v.clamp(22, 40);
    prefs.setDouble('size', size);
    notifyListeners();
  }

  void setHide(bool v) {
    hide = v;
    prefs.setBool('hide', v);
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

  void remember(Range r) {
    lastRange = r;
    prefs.setString('last', r.code);
  }

  /// What to offer next: the same passage when it still has weak verses, else the verses after it.
  Range? get nextRange {
    final r = lastRange;
    if (r == null) return null;
    if (hide && memory.heldIn(r) < r.count) return r;
    return following(r);
  }

  /// The sura [by] steps away: whole when this passage is a whole sura and that one is not too long, else its first verses.
  Range hop(Range r, int by) {
    final s = (r.s - 1 + by) % 114 + 1, whole = Range(s, 1, quran.sura(s).count), all = r.from == 1 && r.to == quran.sura(r.s).count;
    return all && RangeText.countWords(quran, whole) <= mostWords ? whole : stretch(s, 1);
  }

  /// What comes after this passage: the rest of its sura, then the next sura.
  Range following(Range r) => r.to < quran.sura(r.s).count ? after(r) : hop(r, 1);

  Range after(Range r) {
    final s = r.to < quran.sura(r.s).count ? r.s : r.s % 114 + 1, from = s == r.s ? r.to + 1 : 1;
    return stretch(s, from);
  }

  /// From [from], as many verses as make a comfortable recitation.
  Range stretch(int s, int from, {int words = 90}) {
    var to = from;
    final n = quran.sura(s).count;
    while (to < n && RangeText.countWords(quran, Range(s, from, to + 1)) <= words) {
      to++;
    }
    if (n - to <= 2 && RangeText.countWords(quran, Range(s, from, n)) <= words + 40) to = n; // do not leave a tail of a verse or two
    return Range(s, from, to);
  }

  void timed(double? seconds) {
    if (seconds == null) return;
    delay = seconds;
    prefs.setDouble('delay', seconds);
  }

  void Function()? _undo;

  /// Records a recitation; calling it again with corrected marks replaces the last record.
  void record(RangeText t, List<Mark> marks, Set<int> helped, {Set<int> seen = const {}, bool correction = false}) {
    if (correction) _undo?.call();
    _undo = memory.take(t, marks, helped: helped, seen: seen, today: today);
    memory.save();
    notifyListeners();
  }
}
