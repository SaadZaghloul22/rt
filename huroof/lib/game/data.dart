import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// One puzzle: the letters on the wheel and the words to find.
class Level {
  final int index;
  final String letters;
  final List<String> words;
  const Level(this.index, this.letters, this.words);

  int get number => index + 1;
}

/// A run of levels with its own name and colours.
class Chapter {
  final int index;
  final String name;
  final List<Color> sky;
  final Motif motif;
  const Chapter(this.index, this.name, this.sky, this.motif);

  int get first => index * GameData.perChapter;
  int get last => first + GameData.perChapter - 1;
}

enum Motif { dunes, waves, stars, hills, palms, city }

const _chapters = [
  ('الواحة', [Color(0xFF2E9C8F), Color(0xFF13524D)], Motif.palms),
  ('الصحراء', [Color(0xFFE79A4C), Color(0xFF8C3F22)], Motif.dunes),
  ('البحر', [Color(0xFF3A8FD6), Color(0xFF15386E)], Motif.waves),
  ('ليل الصحراء', [Color(0xFF4B3A9E), Color(0xFF140E3A)], Motif.stars),
  ('الجبال', [Color(0xFF6C8FB5), Color(0xFF283A5C)], Motif.hills),
  ('المدينة', [Color(0xFFDB6E7A), Color(0xFF4A1F4F)], Motif.city),
  ('النخيل', [Color(0xFF7DAA3C), Color(0xFF2E4E19)], Motif.palms),
  ('الكثبان', [Color(0xFFD9774B), Color(0xFF5E2318)], Motif.dunes),
  ('الخليج', [Color(0xFF2FA3B5), Color(0xFF0D3D57)], Motif.waves),
  ('السماء', [Color(0xFF2D4C9C), Color(0xFF0A1433)], Motif.stars),
  ('الوديان', [Color(0xFF9A7BC8), Color(0xFF3A2463)], Motif.hills),
  ('الأسواق', [Color(0xFFE0A33C), Color(0xFF6B3A14)], Motif.city),
  ('البساتين', [Color(0xFF3FA36B), Color(0xFF15452B)], Motif.palms),
  ('القمر', [Color(0xFF5A5FB8), Color(0xFF14153D)], Motif.stars),
];

class GameData {
  static const perChapter = 20;

  final List<Level> levels;

  /// Every word the game accepts as a bonus.
  final Set<String> dictionary;
  GameData(this.levels, this.dictionary);

  static Future<GameData> load([AssetBundle? bundle]) async {
    final b = bundle ?? rootBundle;
    final raw = jsonDecode(await b.loadString('assets/data/levels.json')) as List;
    final levels = [
      for (var i = 0; i < raw.length; i++)
        Level(i, (raw[i] as Map)['l'] as String, ((raw[i] as Map)['w'] as List).cast<String>()),
    ];
    final words = (await b.loadString('assets/data/words.txt')).split('\n').map((w) => w.trim()).where((w) => w.isNotEmpty).toSet();
    return GameData(levels, words);
  }

  int get chapterCount => (levels.length + perChapter - 1) ~/ perChapter;

  Chapter chapter(int i) {
    final c = _chapters[i % _chapters.length];
    return Chapter(i, c.$1, c.$2, c.$3);
  }

  Chapter chapterOf(int levelIndex) => chapter(levelIndex ~/ perChapter);
}
