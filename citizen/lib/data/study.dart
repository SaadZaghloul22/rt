import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bank.dart';

/// A finished mock exam.
class Run {
  final bool german;
  final int right, asked;
  final String day;
  const Run(this.german, this.right, this.asked, this.day);
}

/// What the learner has done, kept on the phone.
///
/// Every question sits in a box: 0 never seen, 1 answered wrong, 2 answered right, 3 right again later.
class Study extends ChangeNotifier {
  final SharedPreferences _prefs;
  final Bank bank;
  final DateTime Function() now;
  final _box = <String, int>{};
  final _own = <String, String>{};
  final stamps = <String, String>{};
  final runs = <Run>[];
  bool german = true, arabic = true, senior = false;
  String? land, usState;

  Study(this._prefs, this.bank, {this.now = DateTime.now}) {
    german = _prefs.getBool('german') ?? true;
    arabic = _prefs.getBool('arabic') ?? true;
    senior = _prefs.getBool('senior') ?? false;
    land = _prefs.getString('land');
    if (!bank.states.containsKey(land)) land = null;
    usState = _prefs.getString('usState');
    if (!capitals.containsKey(usState)) usState = null;
    _map('box').forEach((k, v) {
      if (v is int && v >= 1 && v <= 3) _box[k] = v;
    });
    _map('own').forEach((k, v) => _own[k] = '$v');
    _map('stamps').forEach((k, v) => stamps[k] = '$v');
    for (final s in _prefs.getStringList('runs') ?? const <String>[]) {
      final p = s.split('|');
      final right = p.length == 4 ? int.tryParse(p[1]) : null, asked = p.length == 4 ? int.tryParse(p[2]) : null;
      if (right != null && asked != null) runs.add(Run(p[0] == 'de', right, asked, p[3]));
    }
  }

  Map<String, dynamic> _map(String key) {
    try {
      return jsonDecode(_prefs.getString(key) ?? '{}') as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  int box(String id) => _box[id] ?? 0;
  String get today {
    final t = now();
    return '${t.day}.${t.month}.${t.year}';
  }

  void choose({bool? german, bool? arabic, bool? senior, String? land, String? usState}) {
    if (german != null) _prefs.setBool('german', this.german = german);
    if (arabic != null) _prefs.setBool('arabic', this.arabic = arabic);
    if (senior != null) _prefs.setBool('senior', this.senior = senior);
    if (land != null && land != this.land) {
      _prefs.setString('land', this.land = land);
      // Another state means other questions, so its stamp is open again.
      stamps.remove('land');
      _stampCheck('land');
    }
    if (usState != null) _prefs.setString('usState', this.usState = usState);
    notifyListeners();
  }

  /// The questions of a topic; 'land' is the chosen German state, 'de' everything German, 'us' everything American.
  List<Question> germanPool(String topic) => switch (topic) {
        'land' => land == null ? const [] : bank.ofTopic(land!),
        'de' => [...bank.general, if (land != null) ...bank.ofTopic(land!)],
        _ => bank.ofTopic(topic),
      };
  List<Civic> usPool(String topic) => [for (final c in bank.civics) if ((topic == 'us' || c.group == topic) && (!senior || c.senior)) c];
  List<String> _ids(String topic) => usGroups.contains(topic) || topic == 'us' ? [for (final c in usPool(topic)) c.id] : [for (final q in germanPool(topic)) q.id];

  (int, int) progress(String topic) {
    final ids = _ids(topic);
    return (ids.where((i) => box(i) >= 2).length, ids.length);
  }

  List<Question> get germanMistakes => [for (final q in germanPool('de')) if (box(q.id) == 1) q];
  List<Civic> get usMistakes => [for (final c in usPool('us')) if (box(c.id) == 1) c];

  /// Mistakes first, then new ones, then what was right, each in the catalogue's order.
  List<T> _sorted<T>(List<T> all, String Function(T) id) {
    const rank = [1, 0, 2, 3];
    return [for (final wanted in [0, 1, 2, 3]) for (final x in all) if (rank[box(id(x))] == wanted) x];
  }

  List<Question> germanQueue(String topic) => _sorted(germanPool(topic), (q) => q.id);
  List<Civic> usQueue(String topic) => _sorted(usPool(topic), (c) => c.id);

  void answered(String id, bool right) {
    final was = box(id);
    _box[id] = right ? (was >= 2 ? 3 : 2) : 1;
    _prefs.setString('box', jsonEncode(_box));
    for (final t in [...germanTopics, 'land', ...usGroups]) {
      if (_ids(t).contains(id)) _stampCheck(t);
    }
    notifyListeners();
  }

  void _stampCheck(String topic) {
    final (known, all) = progress(topic);
    if (all > 0 && known == all) stamps.putIfAbsent(topic, () => today);
    _prefs.setString('stamps', jsonEncode(stamps));
  }

  // --- Mock exams ---

  static const examSize = 33, examPass = 17, coursePass = 15, examMinutes = 60;
  int get interviewSize => senior ? 10 : 20;
  int get interviewPass => senior ? 6 : 12;
  int get interviewFail => interviewSize - interviewPass + 1;

  /// 30 general questions and 3 of the state, as in the real booklet.
  List<Question> exam(Random r) {
    final general = [...bank.general]..shuffle(r);
    final own = [...germanPool('land')]..shuffle(r);
    final mine = own.take(3).toList();
    return [...general.take(examSize - mine.length), ...mine];
  }

  List<Civic> interview(Random r) => ([...usPool('us')]..shuffle(r)).take(interviewSize).toList();

  void finished(bool german, int right, int asked) {
    runs.insert(0, Run(german, right, asked, today));
    if (runs.length > 20) runs.removeLast();
    _prefs.setStringList('runs', [for (final r in runs) '${r.german ? 'de' : 'us'}|${r.right}|${r.asked}|${r.day}']);
    notifyListeners();
  }

  Run? lastRun(bool german) => runs.where((r) => r.german == german).firstOrNull;

  // --- Answers that depend on where the learner lives ---

  String own(Civic c) => c.number == 62 && usState != null ? capitals[usState]! : _own['${c.number}'] ?? '';
  void setOwn(Civic c, String text) {
    _own['${c.number}'] = text.trim();
    _prefs.setString('own', jsonEncode(_own));
    notifyListeners();
  }
}
