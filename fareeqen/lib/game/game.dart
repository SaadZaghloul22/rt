import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Question {
  final String id;
  final int level;
  final String text;

  /// Null for a challenge: the room decides.
  final String? answer;
  const Question(this.id, this.level, this.text, this.answer);
  int get points => level * 100;
}

class Category {
  final String id;
  final String name;
  final Color color;
  final List<Question> questions;
  const Category(this.id, this.name, this.color, this.questions);
}

/// Reads assets/data/questions.txt.
List<Category> parseCategories(String raw) {
  final out = <Category>[];
  for (final (n, line) in raw.split('\n').map((l) => l.trim()).indexed) {
    if (line.isEmpty || line.startsWith('#')) continue;
    final f = line.split('|').map((s) => s.trim()).toList();
    if (f.length != 3) throw FormatException('fields', line, n + 1);
    if (line.startsWith('@')) {
      out.add(Category(f[0].substring(1), f[1], Color(0xFF000000 | int.parse(f[2], radix: 16)), []));
      continue;
    }
    final level = int.parse(f[0]);
    if (level < 1 || level > 3 || out.isEmpty) throw FormatException('level', line, n + 1);
    final c = out.last;
    c.questions.add(Question('${c.id}-${c.questions.length}', level, f[1], f[2].isEmpty ? null : f[2]));
  }
  return out;
}

Future<List<Category>> loadCategories() async => parseCategories(await rootBundle.loadString('assets/data/questions.txt'));

/// Picks questions the group has not seen; starts a level over once all its questions were used.
class QuestionPicker {
  static const _key = 'used_questions';
  final SharedPreferences prefs;
  final Random random;
  late final Set<String> _used = (prefs.getStringList(_key) ?? const []).toSet();

  QuestionPicker(this.prefs, [Random? random]) : random = random ?? Random();

  Question pick(Category c, int level) {
    final all = c.questions.where((q) => q.level == level).toList();
    var fresh = all.where((q) => !_used.contains(q.id)).toList();
    if (fresh.isEmpty) {
      _used.removeAll(all.map((q) => q.id));
      fresh = all;
    }
    return fresh[random.nextInt(fresh.length)];
  }

  /// Only questions that were really shown count as used.
  Future<void> markUsed(Question q) async {
    _used.add(q.id);
    await prefs.setStringList(_key, _used.toList());
  }
}

class Team {
  final String name;
  final Color color;
  int score = 0;
  bool doubleLeft = true;
  Team(this.name, this.color);
}

class Cell {
  final Category category;
  final Question question;
  bool done = false;
  int? wonBy;
  Cell(this.category, this.question);
}

class Game extends ChangeNotifier {
  static const minCategories = 3;
  static const maxCategories = 6;

  final List<Team> teams;
  final List<Category> categories;
  final QuestionPicker picker;
  late final List<List<Cell>> board = [
    for (final c in categories) [for (var level = 1; level <= 3; level++) Cell(c, picker.pick(c, level))],
  ];
  int turn = 0;
  bool doubled = false;

  Game({required this.teams, required this.categories, required this.picker})
      : assert(teams.length == 2),
        assert(categories.length >= minCategories && categories.length <= maxCategories) {
    // Fix the questions now, so the board is the same however late it is read.
    board.length;
  }

  Iterable<Cell> get cells => board.expand((r) => r);
  bool get over => cells.every((c) => c.done);
  int get left => cells.where((c) => !c.done).length;
  Team get current => teams[turn];

  void open(Cell cell) {
    doubled = false;
    picker.markUsed(cell.question);
  }

  /// The team whose turn it is may double one question per game, before seeing the answer.
  bool useDouble() {
    if (doubled || !current.doubleLeft) return false;
    current.doubleLeft = false;
    doubled = true;
    notifyListeners();
    return true;
  }

  /// What [team] would get for this cell; doubling only helps the team that asked for it.
  int worth(Cell cell, int team) => cell.question.points * (doubled && team == turn ? 2 : 1);

  /// Closes the cell. [winner] is 0, 1 or null when nobody got it.
  void close(Cell cell, int? winner) {
    if (cell.done) return;
    cell.done = true;
    cell.wonBy = winner;
    if (winner != null) teams[winner].score += worth(cell, winner);
    doubled = false;
    turn = 1 - turn;
    notifyListeners();
  }

  /// Null when the scores are level.
  Team? get winner => teams[0].score == teams[1].score ? null : (teams[0].score > teams[1].score ? teams[0] : teams[1]);
}
