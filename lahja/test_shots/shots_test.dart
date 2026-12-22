// ignore_for_file: invalid_use_of_visible_for_testing_member
// Renders the store screens. Run by the CI screenshots job.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lahja/data/dialects.dart';
import 'package:lahja/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
  }
  await cairo.load();
  await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

void main() {
  const size = Size(412, 915);
  const ratio = 2.625;
  final shotKey = GlobalKey();

  Future<void> settle(WidgetTester t, [int ms = 800]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await t.runAsync(() async {
      final ro = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: ratio);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('screenshots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('screenshots', (t) async {
    await loadFonts();
    debugDisableShadows = false;
    t.view.physicalSize = size * ratio;
    t.view.devicePixelRatio = ratio;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'best_masri': 100, 'best_saidi': 80, 'best_kuwaiti': 60});
    final prefs = await SharedPreferences.getInstance();
    final all = parseDialects(File('assets/data/dialects.txt').readAsStringSync());
    await t.pumpWidget(RepaintBoundary(key: shotKey, child: LahjaApp(dialects: all, prefs: prefs, checkUpdates: false)));
    await settle(t);
    await shot(t, '01_home');

    Future<void> play(String id, {required int wrong, String? tag}) async {
      final d = all.firstWhere((x) => x.id == id);
      final card = find.byKey(Key('dialect-$id'));
      await t.scrollUntilVisible(card, 120, scrollable: find.byType(Scrollable).first);
      await settle(t, 300);
      await t.tap(card);
      await settle(t);
      for (var i = 0; i < Quiz.length; i++) {
        final q = d.questions.firstWhere((q) => q.word == t.widget<Text>(find.byKey(const Key('word'))).data);
        if (i == 2 && tag != null) await shot(t, '${tag}_question');
        final options = [for (var k = 0; k < 4; k++) t.widget<Text>(find.descendant(of: find.byKey(Key('opt-$k')), matching: find.byType(Text))).data];
        final right = options.indexOf(q.answer);
        await t.tap(find.byKey(Key('opt-${i < wrong ? (right + 1) % 4 : right}')));
        await settle(t, 400);
        if (i == 0 && wrong > 0 && tag != null) await shot(t, '${tag}_wrong');
        if (i == 5 && tag != null) await shot(t, '${tag}_right');
        await t.tap(find.byKey(const Key('next')));
        await settle(t, 500);
      }
      if (tag != null) await shot(t, '${tag}_result');
      await t.tap(find.byKey(const Key('others')));
      await settle(t);
    }

    await play('saidi', wrong: 0, tag: '02_saidi');
    await play('kuwaiti', wrong: 3, tag: '03_kuwaiti');
    await play('maghribi', wrong: 7, tag: '04_maghribi');

    await t.pumpWidget(const SizedBox());
    await settle(t, 300);
    debugDisableShadows = true;
  });
}
