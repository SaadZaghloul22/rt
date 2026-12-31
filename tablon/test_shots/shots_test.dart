// ignore_for_file: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tablon/core/say.dart';
import 'package:tablon/data/lamps.dart';
import 'package:tablon/main.dart';

import 'shot_kit.dart';

void main() {
  testWidgets('screenshots', (t) async {
    await loadFonts();
    debugDisableShadows = false;
    phone(t, const Size(412, 860));
    Dialect.egyptian.value = true;
    SharedPreferences.setMockInitialValues({'best': 8});
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(RepaintBoundary(key: shotKey, child: TablonApp(prefs: prefs, checkUpdates: false)));
    await t.runAsync(() async {
      for (final l in lamps) {
        await precacheImage(AssetImage(l.asset), shotKey.currentContext!);
      }
    });
    await settle(t);
    await shot(t, '01_off');
    await tapOn(t, 'brake');
    await settle(t, 200);
    await tapOn(t, 'start');
    await settle(t, 500);
    await shot(t, '02_selftest');
    await settle(t, 3500);
    await tapOn(t, 'sw-handbrake');
    await tapOn(t, 'sw-seatbelt');
    await tapOn(t, 'sw-low_beam');
    await tapOn(t, 'gear-D');
    await settle(t, 200);
    final finger = await t.startGesture(t.getCenter(find.byKey(const Key('gas'))));
    await settle(t, 9000);
    await tapOn(t, 'sw-turn_left');
    await settle(t, 250);
    await shot(t, '03_driving');
    await finger.up();
    await tapOn(t, 'style');
    await settle(t, 200);
    for (var i = 0; i < 3; i++) {
      await tapOn(t, 'fault');
    }
    await settle(t, 900);
    await shot(t, '04_faults');
    await tapOn(t, 'panel-oil');
    await settle(t);
    await shot(t, '05_lamp');
    await t.binding.handlePopRoute();
    await settle(t);
    await tapOn(t, 'tab-lamps');
    await settle(t);
    await shot(t, '06_lamps');
    await tapOn(t, 'open-finder');
    await settle(t);
    await tapOn(t, 'color-red');
    await tapOn(t, 'shape-circle');
    await settle(t);
    await shot(t, '10_finder');
    await t.binding.handlePopRoute();
    await settle(t);
    await tapOn(t, 'open-cases');
    await settle(t);
    await tapOn(t, 'case-flicker');
    await settle(t);
    await shot(t, '11_cases');
    await t.binding.handlePopRoute();
    await settle(t);
    Dialect.set(false);
    await settle(t);
    await tapOn(t, 'tab-lamps');
    await settle(t);
    await shot(t, '12_lamps_plain');
    await tapOn(t, 'open-cases');
    await settle(t);
    await tapOn(t, 'case-engine_flash');
    await settle(t);
    await shot(t, '13_cases_plain');
    await t.binding.handlePopRoute();
    await settle(t);
    await tapOn(t, 'open-finder');
    await settle(t);
    await tapOn(t, 'color-red');
    await tapOn(t, 'shape-circle');
    await settle(t);
    await shot(t, '14_finder_plain');
    await t.binding.handlePopRoute();
    await settle(t);
    await tapOn(t, 'tab-dash');
    await settle(t);
    await shot(t, '15_dash_plain');
    await tapOn(t, 'tab-lamps');
    await settle(t);
    Dialect.set(true);
    await settle(t);
    await tapOn(t, 'tab-exam');
    await settle(t);
    await shot(t, '07_exam');
    await tapOn(t, 'begin');
    await settle(t);
    await shot(t, '08_question');
    await tapOn(t, 'opt-0');
    await settle(t);
    await shot(t, '09_answer');
    await t.pumpWidget(const SizedBox());
    await settle(t, 300);
    debugDisableShadows = true;
  });
}
