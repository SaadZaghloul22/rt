// ignore_for_file: invalid_use_of_visible_for_testing_member
// Renders the store screens. Run by the CI screenshots job.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:henna/data/look.dart';
import 'package:henna/data/words.dart';
import 'package:henna/kit/kit.dart';
import 'package:henna/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_kit.dart';

const names = {'ar': 'نورة', 'en': 'Sara', 'ur': 'عائشہ', 'hi': 'प्रिया', 'bn': 'নুসরাত'};

void main() {
  for (final lang in spoken) {
    testWidgets('screenshots $lang', (t) async {
      await t.runAsync(loadFonts);
      phone(t);
      SharedPreferences.setMockInitialValues({'name': names[lang]!});
      final prefs = await SharedPreferences.getInstance();
      Lang.picked.value = lang;
      final shelf = Shelf(prefs);
      await t.pumpWidget(RepaintBoundary(key: shotKey, child: HennaApp(shelf: shelf, checkUpdates: false, wall: 10)));
      Future<void> pictures() async {
        await settle(t);
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1200)));
        await settle(t);
      }

      await pictures();
      await shot(t, '${lang}_01_wall');

      Future<void> open(Look look, String name, {bool steps = false}) async {
        shelf.kept
          ..clear()
          ..add(look);
        shelf.choose();
        await t.tap(find.text(words[lang]!['saved']!).last);
        await pictures();
        await t.tapAt(t.getTopLeft(find.byKey(const Key('kept-0'))) + const Offset(40, 100));
        await settle(t);
        if (steps) {
          await t.tap(find.byKey(const Key('steps')));
          await settle(t, 300);
          for (var i = 0; i < 2; i++) {
            await t.tap(find.byKey(const Key('next')));
            await settle(t, 2200);
          }
          await settle(t, 200);
        }
        await shot(t, '${lang}_$name');
        await goBack(t);
        await settle(t);
        if (steps) {
          await goBack(t);
          await settle(t);
        }
      }

      await open(Look(style: 'indian', body: 'hand', seed: 7, name: names[lang]!, skin: 1), '02_name');
      await open(const Look(style: 'khaleeji', body: 'hand', seed: 3), '03_khaleeji');
      await open(const Look(style: 'indian', body: 'palm', seed: 6, skin: 1), '04_steps', steps: true);
      await open(const Look(style: 'sudani', body: 'foot', seed: 5, skin: 3), '05_foot');
      await t.tap(find.byIcon(Icons.gesture_rounded));
      await pictures();
      await shot(t, '${lang}_06_learn');
      await t.pumpWidget(const SizedBox());
      await settle(t, 300);
      phoneOff();
    });
  }
}
