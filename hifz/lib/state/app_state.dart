import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ear/ear.dart';
import '../ear/finder.dart';
import '../ear/match.dart';
import '../l10n/strings.dart';
import '../quran/quran.dart';
import 'memory.dart';

typedef _Recited = ({RangeText text, List<Mark> marks, Set<int> helped, Set<int> seen});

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
    alert = (prefs.getInt('alert') ?? 2).clamp(0, 2);
    drillRange = Range.read(prefs.getString('drill'), quran);
    drillPiece = prefs.getInt('drill_piece') ?? 0;
  }

  /// A passage of more words (about four pages) is long: after one sura the next one is offered in parts.
  static const manyWords = 500;

  /// The longest passage to learn in one sitting.
  static const mostNew = 150;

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

  /// When he slips on a word: 0 nothing, 1 the phone shakes, 2 it shakes and gives a soft sound.
  late int alert;

  /// What he is learning, and how far he has come in it.
  Range? drillRange;
  late int drillPiece;

  Future<Finder>? _finder;

  /// The index of the whole Quran, made the first time it is needed.
  Future<Finder> get finder => _finder ??= Finder.build(quran);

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

  void setAlert(int v) {
    alert = v.clamp(0, 2);
    prefs.setInt('alert', alert);
    notifyListeners();
  }

  /// Called when he slips on a word.
  void slipped() {
    if (alert > 0) ear.alert(sound: alert == 2).catchError((_) {});
  }

  void drillAt(Range r, int piece) {
    drillRange = r;
    drillPiece = piece;
    prefs.setString('drill', r.code);
    prefs.setInt('drill_piece', piece);
    notifyListeners();
  }

  /// The suras he was last tested on.
  int? get quizFrom => prefs.getInt('quiz_from')?.clamp(1, 114);
  int? get quizTo => prefs.getInt('quiz_to')?.clamp(quizFrom ?? 1, 114);
  void quizOn(int from, int to) {
    prefs.setInt('quiz_from', from);
    prefs.setInt('quiz_to', to);
  }

  void drillDone() {
    drillRange = null;
    drillPiece = 0;
    prefs.remove('drill');
    prefs.remove('drill_piece');
    notifyListeners();
  }

  /// What to learn now: what he has begun, else the first verses he does not hold yet after his last passage.
  Range get newRange {
    final d = drillRange;
    if (d != null) return d;
    final l = lastRange;
    if (l == null) return stretch(114, 1, words: 40);
    for (var a = l.from; a <= quran.sura(l.s).count; a++) {
      if (!memory.held(l.s, a)) return stretch(l.s, a, words: 40);
    }
    return stretch(l.s % 114 + 1, 1, words: 40);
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
    if (!hide || memory.heldIn(r) == r.count) return following(r);
    if (RangeText.fits(quran, r, manyWords)) return r;
    for (var a = r.from; a <= r.to; a++) {
      if (!memory.held(r.s, a)) return Range(r.s, a, r.to); // a long one goes on from where he stopped
    }
    return r;
  }

  /// The number of the sura [by] steps away.
  static int step(int s, int by) => (s - 1 + by) % 114 + 1;

  /// The sura [by] steps away: whole when this passage is a whole sura, else its first verses.
  Range hop(Range r, int by) {
    final s = step(r.s, by), whole = Range(s, 1, quran.sura(s).count), all = r.from == 1 && r.to == quran.sura(r.s).count;
    return all ? whole : stretch(s, 1);
  }

  /// What comes after this passage: the rest of its sura, then the next sura.
  Range following(Range r) {
    if (r.to < quran.sura(r.s).count) return after(r);
    final next = hop(r, 1);
    return RangeText.fits(quran, next, manyWords) ? next : stretch(next.s, 1);
  }

  /// What to offer after a recitation: the rest of the passage when he stopped on the way, else what comes after it.
  Range onward(RangeText t, List<Mark> marks) {
    final last = marks.lastIndexWhere((m) => m != Mark.none);
    if (last < 0) return t.range;
    final from = t.spots[last].ayah + (t.closes(last) ? 1 : 0);
    return from > t.range.to ? following(t.range) : Range(t.range.s, from, t.range.to);
  }

  Range after(Range r) {
    final s = r.to < quran.sura(r.s).count ? r.s : r.s % 114 + 1, from = s == r.s ? r.to + 1 : 1;
    return stretch(s, from);
  }

  /// From [from], as many verses as make a comfortable recitation.
  Range stretch(int s, int from, {int words = 90}) {
    var to = from;
    final n = quran.sura(s).count;
    while (to < n && RangeText.fits(quran, Range(s, from, to + 1), words)) {
      to++;
    }
    if (n - to <= 2 && RangeText.countWords(quran, Range(s, from, n)) <= words * 1.45) to = n; // do not leave a tail of a verse or two
    return Range(s, from, to);
  }

  void timed(double? seconds) {
    if (seconds == null) return;
    delay = seconds;
    prefs.setDouble('delay', seconds);
  }

  /// He could not go on from this verse.
  void lapse(int s, int ayah) {
    memory.lapse(s, ayah, today);
    memory.save();
    notifyListeners();
  }

  /// The last recitations, each with the way back to before it.
  final _taken = <(_Recited, void Function())>[];

  /// Records a recitation. Called again for the same one (more was said, or marks were corrected) it replaces its record,
  /// also when another sura was recorded since.
  void record(RangeText t, List<Mark> marks, Set<int> helped, {Set<int> seen = const {}}) => _retake(t, (text: t, marks: marks, helped: helped, seen: seen));

  /// As if it had not been recited.
  void forget(RangeText t) => _retake(t, null);

  void _retake(RangeText t, _Recited? now) {
    final at = _taken.indexWhere((x) => identical(x.$1.text, t));
    if (at < 0 && now == null) return;
    final again = at < 0 ? const <_Recited>[] : [for (final x in _taken.skip(at + 1)) x.$1];
    if (at >= 0) {
      _taken[at].$2();
      _taken.removeRange(at, _taken.length);
    }
    for (final x in [?now, ...again]) {
      _taken.add((x, memory.take(x.text, x.marks, helped: x.helped, seen: x.seen, today: today)));
    }
    if (_taken.length > 8) _taken.removeAt(0);
    memory.save();
    notifyListeners();
  }
}
