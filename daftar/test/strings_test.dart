import 'dart:io';

import 'package:daftar/l10n/strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every language has the same keys and placeholders', () {
    final base = texts['en']!;
    for (final l in appLangs) {
      final m = texts[l]!;
      expect(m.keys.toSet(), base.keys.toSet(), reason: l);
      for (final k in base.keys) {
        final want = RegExp(r'\{(\w+)\}').allMatches(base[k]!).map((x) => x[1]).toSet();
        final got = RegExp(r'\{(\w+)\}').allMatches(m[k]!).map((x) => x[1]).toSet();
        expect(got, want, reason: '$l/$k');
        expect(m[k]!.trim(), isNotEmpty, reason: '$l/$k');
      }
    }
  });

  test('every text key used in the code exists', () {
    final used = <String>{};
    final pattern = RegExp(r"""(?:\.t|\.tr|tx\([^,]+,)\s*\(?\s*'([a-z_0-9]+)'""");
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final m in pattern.allMatches(f.readAsStringSync())) {
        used.add(m[1]!);
      }
    }
    expect(used, isNotEmpty);
    expect(used.difference(texts['en']!.keys.toSet()), isEmpty);
  });
}
