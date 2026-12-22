// ignore_for_file: invalid_use_of_visible_for_testing_member
// Renders the store screens. Run by the CI screenshots job.
import 'dart:io';

import 'package:beads/data/beads.dart';
import 'package:beads/data/pattern.dart';
import 'package:beads/data/words.dart';
import 'package:beads/kit/kit.dart';
import 'package:beads/main.dart';
import 'package:beads/screens/photo_screen.dart';
import 'package:beads/services/convert.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_kit.dart';

const names = {'en': 'Emma', 'de': 'Mia', 'fr': 'Léa', 'es': 'Lucía', 'ja': 'さくら', 'ar': 'نور'};

void main() {
  final brands = parseBrands(File('assets/data/beads.txt').readAsStringSync());
  final ready = parseReady(File('assets/data/patterns.txt').readAsStringSync());
  for (final lang in spoken) {
    testWidgets('screenshots $lang', (t) async {
      await t.runAsync(loadFonts);
      phone(t);
      SharedPreferences.setMockInitialValues({'brand': lang == 'en' ? 'perler' : 'hama'});
      final prefs = await SharedPreferences.getInstance();
      Lang.picked.value = lang;
      final box = Box(prefs, brands, ready);
      await t.pumpWidget(RepaintBoundary(key: shotKey, child: BeadsApp(box: box, checkUpdates: false)));
      await settle(t);
      await shot(t, '${lang}_01_home');

      // The photo of the example is a picture drawn for it: test_shots/photo.jpg.
      final photo = (await t.runAsync(() async => Photo.open(File('test_shots/photo.jpg').readAsBytesSync())))!;
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(MaterialPageRoute<void>(builder: (_) => PhotoScreen(box: box, photo: photo)));
      await settle(t);
      await t.tap(find.byKey(const Key('size-3')));
      await settle(t);
      await shot(t, '${lang}_02_photo');
      await t.tap(find.byKey(const Key('make')));
      await settle(t);
      await shot(t, '${lang}_03_list');
      await goBack(t);
      await settle(t);

      await tapOn(t, 'ready-frog');
      await settle(t);
      await t.tap(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('need-')).first);
      await settle(t);
      await shot(t, '${lang}_04_follow');
      await goBack(t);
      await settle(t);

      await t.drag(find.byType(Scrollable).first, const Offset(0, 4000));
      await settle(t);
      await tapOn(t, 'word');
      await settle(t);
      await t.enterText(find.byKey(const Key('word-input')), names[lang]!);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 700)));
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t);
      await shot(t, '${lang}_05_word');
      await t.pumpWidget(const SizedBox());
      await settle(t, 300);
      phoneOff();
    });
  }
}
