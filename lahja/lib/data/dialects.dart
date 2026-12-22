import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class Question {
  final String word;
  final String answer;
  final List<String> options;

  /// A question about the place, not the meaning of a word.
  final bool fact;
  const Question(this.word, this.answer, this.options, {this.fact = false});

  Question shuffled(Random rnd) => Question(word, answer, [...options]..shuffle(rnd), fact: fact);
}

class Dialect {
  final String id;
  final String adjective;
  final String place;
  final Color color;
  final List<Question> questions;
  const Dialect(this.id, this.adjective, this.place, this.color, this.questions);
}

/// Reads assets/data/dialects.txt. The first option of every line is the right one.
List<Dialect> parseDialects(String raw) {
  final out = <Dialect>[];
  for (final (n, line) in raw.split('\n').map((l) => l.trim()).indexed) {
    if (line.isEmpty || line.startsWith('#')) continue;
    final f = line.split('|').map((s) => s.trim()).toList();
    if (line.startsWith('@')) {
      if (f.length != 4) throw FormatException('dialect header', line, n + 1);
      out.add(Dialect(f[0].substring(1), f[1], f[2], Color(0xFF000000 | int.parse(f[3], radix: 16)), []));
      continue;
    }
    if (f.length != 5 || out.isEmpty) throw FormatException('question', line, n + 1);
    final fact = f[0].startsWith('?');
    out.last.questions.add(Question(fact ? f[0].substring(1) : f[0], f[1], f.sublist(1), fact: fact));
  }
  return out;
}

Future<List<Dialect>> loadDialects() async => parseDialects(await rootBundle.loadString('assets/data/dialects.txt'));

/// One round: ten questions picked at random from the dialect.
class Quiz {
  static const length = 10;

  final Dialect dialect;
  final List<Question> questions;
  int index = 0;
  int score = 0;
  int? picked;

  Quiz(this.dialect, Random rnd)
      : questions = ([...dialect.questions]..shuffle(rnd)).take(length).map((q) => q.shuffled(rnd)).toList();

  Question get current => questions[index];
  bool get last => index == questions.length - 1;
  int get percent => (score * 100 / questions.length).round();

  /// Records the first answer only; returns whether it was right.
  bool pick(int option) {
    if (picked != null) return current.options[picked!] == current.answer;
    picked = option;
    final ok = current.options[option] == current.answer;
    if (ok) score++;
    return ok;
  }

  /// Moves on; false when the round is over.
  bool next() {
    if (last) return false;
    index++;
    picked = null;
    return true;
  }
}

/// The verdict written on the result sign.
({String title, String line}) verdict(Dialect d, int percent) => switch (percent) {
      100 => (title: '${d.adjective} أصلي', line: 'ولا غلطة! أهل ${d.place} نفسهم هيسألوك إنت منين.'),
      >= 80 => (title: '${d.adjective} على أصوله', line: 'فاهم الكلام وفاهم اللي ورا الكلام.'),
      >= 60 => (title: 'نص ${d.adjective} ونص ضيف', line: 'هتمشي أمورك، بس خليك جنب حد من البلد.'),
      >= 40 => (title: 'ضيف على ${d.place}', line: 'بتهز راسك كتير وإنت مش فاهم أوي.'),
      _ => (title: 'لسه على الحدود', line: 'محتاج تقضّي إجازة كاملة في ${d.place}.'),
    };
