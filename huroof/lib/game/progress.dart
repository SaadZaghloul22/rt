import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';

enum Outcome { found, again, bonus, bonusAgain, wrong, tooShort }

/// The player's place in the game and everything found in the current level, kept in preferences.
class Progress extends ChangeNotifier {
  static const startCoins = 100;
  static const hintCost = 25;
  static const levelReward = 10;
  static const chapterReward = 40;
  static const bonusReward = 2;
  static const giftCoins = 30;

  final SharedPreferences prefs;
  final GameData data;
  Progress(this.prefs, this.data)
      : level = prefs.getInt('level') ?? 0,
        coins = prefs.getInt('coins') ?? startCoins,
        found = prefs.getStringList('found') ?? [],
        bonus = (prefs.getStringList('bonus') ?? []).toSet(),
        revealed = _readRevealed(prefs.getStringList('revealed') ?? []),
        bonusTotal = prefs.getInt('bonus_total') ?? 0,
        haptics = prefs.getBool('haptics') ?? true,
        giftDay = prefs.getString('gift_day') ?? '';

  int level;
  int coins;
  List<String> found;
  Set<String> bonus;

  /// Letters shown by hints: word -> positions.
  Map<String, Set<int>> revealed;
  int bonusTotal;
  bool haptics;
  String giftDay;

  bool get finishedAll => level >= data.levels.length;
  Level get current => data.levels[min(level, data.levels.length - 1)];
  Chapter get chapter => data.chapterOf(min(level, data.levels.length - 1));

  /// A word counts as found when typed or when hints showed every letter.
  bool isFound(String w) => found.contains(w) || (revealed[w]?.length ?? 0) >= w.length;

  bool get complete => !finishedAll && current.words.every(isFound);

  static Map<String, Set<int>> _readRevealed(List<String> raw) {
    final m = <String, Set<int>>{};
    for (final r in raw) {
      final i = r.indexOf(':');
      if (i <= 0) continue;
      final p = int.tryParse(r.substring(i + 1));
      if (p != null) (m[r.substring(0, i)] ??= {}).add(p);
    }
    return m;
  }

  /// Writes everything at once: each setter updates the in-memory copy immediately,
  /// so nothing is lost if the app closes before the disk write ends.
  Future<void> _save() => Future.wait([
        prefs.setInt('level', level),
        prefs.setInt('coins', coins),
        prefs.setStringList('found', found),
        prefs.setStringList('bonus', bonus.toList()),
        prefs.setStringList('revealed', [for (final e in revealed.entries) for (final p in e.value) '${e.key}:$p']),
        prefs.setInt('bonus_total', bonusTotal),
      ]);

  /// Checks a word spelled on the wheel.
  Outcome submit(String word) {
    if (word.length < 3) return Outcome.tooShort;
    final lvl = current;
    if (lvl.words.contains(word)) {
      if (isFound(word)) return Outcome.again;
      found = [...found, word];
      _save();
      notifyListeners();
      return Outcome.found;
    }
    if (data.dictionary.contains(word)) {
      if (bonus.contains(word)) return Outcome.bonusAgain;
      bonus = {...bonus, word};
      bonusTotal++;
      coins += bonusReward;
      _save();
      notifyListeners();
      return Outcome.bonus;
    }
    return Outcome.wrong;
  }

  /// Shows one hidden letter of the shortest unfound word. Returns the word, or null when it was not possible.
  String? hint() {
    if (coins < hintCost || complete || finishedAll) return null;
    final open = current.words.where((w) => !isFound(w)).toList()..sort((a, b) => a.length.compareTo(b.length));
    if (open.isEmpty) return null;
    final w = open.first;
    final shown = revealed[w] ?? {};
    // Reveal from the start of the word, so hints read naturally.
    final pos = List.generate(w.length, (i) => i).firstWhere((i) => !shown.contains(i));
    revealed = {...revealed, w: {...shown, pos}};
    coins -= hintCost;
    _save();
    notifyListeners();
    return w;
  }

  /// Moves to the next level and pays the reward. Returns the coins earned.
  Future<int> finishLevel() async {
    if (!complete) return 0;
    final endOfChapter = (level + 1) % GameData.perChapter == 0 || level + 1 == data.levels.length;
    final reward = levelReward + (endOfChapter ? chapterReward : 0);
    coins += reward;
    level++;
    found = [];
    bonus = {};
    revealed = {};
    await _save();
    notifyListeners();
    return reward;
  }

  static String dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  bool giftReady([DateTime? now]) => giftDay != dayKey(now ?? DateTime.now());

  Future<bool> claimGift([DateTime? now]) async {
    final today = dayKey(now ?? DateTime.now());
    if (giftDay == today) return false;
    giftDay = today;
    coins += giftCoins;
    await prefs.setString('gift_day', today);
    await _save();
    notifyListeners();
    return true;
  }

  Future<void> setHaptics(bool v) async {
    haptics = v;
    await prefs.setBool('haptics', v);
    notifyListeners();
  }
}
