import 'package:flutter_test/flutter_test.dart';
import 'package:huroof/game/data.dart';

Map<String, int> count(String s) {
  final m = <String, int>{};
  for (final c in s.split('')) {
    m[c] = (m[c] ?? 0) + 1;
  }
  return m;
}

bool fits(String w, String letters) {
  final have = count(letters);
  return count(w).entries.every((e) => (have[e.key] ?? 0) >= e.value);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every level is solvable and clean', () async {
    final d = await GameData.load();
    expect(d.levels.length, greaterThanOrEqualTo(250));
    expect(d.dictionary.length, greaterThan(5000));
    final seen = <String>{};
    for (final l in d.levels) {
      final sorted = (l.letters.split('')..sort()).join();
      expect(seen.add(sorted), isTrue, reason: 'level ${l.number} repeats letters');
      expect(l.letters.length, inInclusiveRange(4, 7), reason: 'level ${l.number}');
      expect(l.words.length, greaterThanOrEqualTo(3), reason: 'level ${l.number}');
      expect(l.words.toSet().length, l.words.length, reason: 'level ${l.number}');
      expect(l.words.any((w) => w.length == l.letters.length), isTrue, reason: 'level ${l.number} has a word using every letter');
      for (final w in l.words) {
        expect(w.length, greaterThanOrEqualTo(3));
        expect(fits(w, l.letters), isTrue, reason: 'level ${l.number}: $w');
        expect(d.dictionary.contains(w), isTrue, reason: w);
        expect(RegExp('[ءؤئآىأإ]').hasMatch(w), isFalse, reason: w);
      }
    }
  });

  test('levels grow harder and chapters cover them all', () async {
    final d = await GameData.load();
    expect(d.levels.first.letters.length, 4);
    expect(d.levels.last.letters.length, greaterThanOrEqualTo(6));
    expect(d.chapterCount * GameData.perChapter, greaterThanOrEqualTo(d.levels.length));
    expect(d.chapterOf(0).name, 'الواحة');
    expect(d.chapterOf(20).index, 1);
  });
}
