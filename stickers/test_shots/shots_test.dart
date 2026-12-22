// ignore_for_file: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stickers/data/packs.dart';
import 'package:stickers/main.dart';

import 'shot_kit.dart';

void main() {
  testWidgets('screenshots', (t) async {
    await loadFonts();
    debugDisableShadows = false;
    phone(t, const Size(412, 860));
    SharedPreferences.setMockInitialValues({});
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('stickers'), (call) async => switch (call.method) {
          'targets' => ['com.whatsapp'],
          'added' => call.arguments == 'jamal' ? ['com.whatsapp'] : <String>[],
          _ => null,
        });
    final packs = [
      for (final p in (jsonDecode(File('assets/stickers/packs.json').readAsStringSync()) as List<dynamic>).cast<Map<String, dynamic>>())
        StickerPack(p['id'] as String, p['name'] as String,
            [for (final s in (p['stickers'] as List<dynamic>).cast<Map<String, dynamic>>()) 'assets/stickers/${p['id']}/${s['file']}']),
    ];
    // Real pictures load outside the fake clock.
    Future<void> real(int ms) async {
      for (var i = 0; i < ms ~/ 100; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await t.pumpWidget(RepaintBoundary(key: shotKey, child: StickersApp(packs: packs, bridge: StickerBridge(), checkUpdates: false)));
    await real(3000);
    await shot(t, '01_home');
    await tapOn(t, 'maker');
    await real(800);
    await t.enterText(find.byKey(const Key('name')), 'محمد');
    await real(500);
    await shot(t, '02_maker');
    await t.drag(find.byType(GridView), const Offset(0, -560));
    await real(700);
    await shot(t, '03_maker_more');
    await t.binding.handlePopRoute();
    await real(800);
    var n = 4;
    for (final p in packs) {
      await tapOn(t, 'pack-${p.id}');
      await real(2500);
      await shot(t, '0${n}_${p.id}');
      n++;
      await t.binding.handlePopRoute();
      await real(700);
    }
    await t.pumpWidget(const SizedBox());
    await settle(t, 300);
    debugDisableShadows = true;
  });
}
