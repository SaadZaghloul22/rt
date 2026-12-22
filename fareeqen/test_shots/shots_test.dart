// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:math';

import 'package:fareeqen/game/game.dart';
import 'package:fareeqen/kit/kit.dart';
import 'package:fareeqen/main.dart';
import 'package:fareeqen/screens/setup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_kit.dart';

void main() {
  testWidgets('screenshots', (t) async {
    await loadFonts();
    debugDisableShadows = false;
    phone(t);
    SharedPreferences.setMockInitialValues({'team_0': 'العيلة', 'team_1': 'الصحاب'});
    final prefs = await SharedPreferences.getInstance();
    final all = parseCategories(File('assets/data/questions.txt').readAsStringSync());
    await t.pumpWidget(RepaintBoundary(
      key: shotKey,
      child: KitApp(info: appInfo, checkUpdates: false, home: SetupScreen(categories: all, prefs: prefs, random: Random(5))),
    ));
    await settle(t);
    await shot(t, '01_setup');
    await tapOn(t, 'start');
    await settle(t);

    var n = 0;
    Future<void> ask(String cat, int level, String to, {bool twice = false, String? name}) async {
      await tapOn(t, 'cell-$cat-$level');
      await settle(t);
      if (twice) await tapOn(t, 'double');
      for (var i = 0; i < 9; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      await settle(t);
      if (name != null) await shot(t, '${name}_question');
      if (cat != 'tahadi') {
        await tapOn(t, 'show');
        await settle(t);
        if (name != null) await shot(t, '${name}_answer');
      }
      await tapOn(t, to);
      await settle(t);
      n++;
    }

    await ask('amthal', 1, 'to-0', name: '02');
    await ask('geo', 2, 'to-1', twice: true, name: '03');
    await ask('alghaz', 3, 'to-0', name: '04');
    await ask('tahadi', 2, 'to-1', name: '05');
    await ask('geo', 1, 'to-none');
    await shot(t, '06_board');
    for (final c in ['amthal', 'geo', 'alghaz', 'tahadi']) {
      for (var level = 1; level <= 3; level++) {
        final done = {'amthal-1', 'geo-2', 'alghaz-3', 'tahadi-2', 'geo-1'}.contains('$c-$level');
        if (!done) await ask(c, level, n % 3 == 0 ? 'to-0' : 'to-1');
      }
    }
    await shot(t, '07_winner');

    await t.pumpWidget(const SizedBox());
    await settle(t, 300);
    debugDisableShadows = true;
  });
}
