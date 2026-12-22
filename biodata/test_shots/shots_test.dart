// ignore_for_file: invalid_use_of_visible_for_testing_member
// Renders the store screens. Run by the CI screenshots job.
import 'package:biodata/data/bio.dart';
import 'package:biodata/data/words.dart';
import 'package:biodata/kit/kit.dart';
import 'package:biodata/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_kit.dart';

void main() {
  for (final lang in spoken) {
    testWidgets('screenshots $lang', (t) async {
      await t.runAsync(loadFonts);
      phone(t);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      Lang.picked.value = lang;
      final desk = Desk(prefs);
      await t.pumpWidget(RepaintBoundary(key: shotKey, child: BiodataApp(desk: desk, checkUpdates: false)));
      await settle(t);
      await shot(t, '${lang}_01_home');

      await tapOn(t, 'make');
      await settle(t);
      final bio = desk.bios.first;
      bio.values.addAll(sample(lang).values);
      await goBack(t);
      await settle(t);
      await t.tap(find.text(words[lang]!['edit']!).first);
      await settle(t);
      await t.drag(find.byKey(const Key('form')), const Offset(0, -330));
      await settle(t);
      await shot(t, '${lang}_05_form');
      await t.tap(find.byKey(const Key('open-page')));
      await settle(t);
      for (final (i, d) in const [(2, 0), (3, 4), (4, 1), (6, 8), (7, 3)]) {
        await t.scrollUntilVisible(find.byKey(Key('design-$d')), 70, scrollable: find.byType(Scrollable).last);
        await settle(t, 200);
        await t.tap(find.byKey(Key('design-$d')));
        await settle(t);
        await shot(t, '${lang}_0${i}_page');
        await t.scrollUntilVisible(find.byKey(const Key('design-0')), -70, scrollable: find.byType(Scrollable).last);
        await settle(t, 200);
      }
      await t.pumpWidget(const SizedBox());
      await settle(t, 300);
      phoneOff();
    });
  }
}
