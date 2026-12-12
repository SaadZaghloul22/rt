// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huroof/game/data.dart';
import 'package:huroof/game/progress.dart';
import 'package:huroof/main.dart';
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

  Future<void> settle(WidgetTester t, [int ms = 900]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await t.runAsync(() async {
      final ro = shotKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: ratio);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('screenshots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  List<int> path(String letters, String word) {
    final used = <int>{};
    return [
      for (final ch in word.split(''))
        () {
          final i = List.generate(letters.length, (k) => k).firstWhere((k) => letters[k] == ch && !used.contains(k));
          used.add(i);
          return i;
        }(),
    ];
  }

  Future<TestGesture> hold(WidgetTester t, String letters, String word) async {
    final idx = path(letters, word);
    final g = await t.startGesture(t.getCenter(find.byKey(Key('letter-${idx.first}'))));
    await t.pump();
    for (final i in idx.skip(1)) {
      await g.moveTo(t.getCenter(find.byKey(Key('letter-$i'))));
      await t.pump(const Duration(milliseconds: 40));
    }
    return g;
  }

  Future<void> spell(WidgetTester t, String letters, String word) async {
    final g = await hold(t, letters, word);
    await g.up();
    await settle(t, 400);
  }

  testWidgets('screenshots', (tester) async {
    await loadFonts();
    debugDisableShadows = false;
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    final data = (await tester.runAsync(GameData.load))!;

    Future<Progress> open(int level, {int coins = 340}) async {
      SharedPreferences.setMockInitialValues({'level': level, 'coins': coins, 'gift_day': ''});
      final p = Progress(await SharedPreferences.getInstance(), data);
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: HuroofApp(key: ValueKey('app-$level'), progress: p, checkUpdates: false)));
      await settle(tester);
      return p;
    }

    Future<void> play() async {
      await tester.tap(find.byKey(const Key('play')));
      await settle(tester);
    }

    // 1. Home in the first chapter.
    await open(6);
    await shot(tester, '01_home');

    // 2. Spelling a word in a 5-letter level.
    final a = data.levels[44];
    await open(44);
    await play();
    await spell(tester, a.letters, a.words[0]);
    await spell(tester, a.letters, a.words[2]);
    final g = await hold(tester, a.letters, a.words.last);
    await settle(tester, 300);
    await shot(tester, '02_spelling');
    await g.up();
    await settle(tester, 600);

    // 3. A bigger board with found words and a hint, in the sea chapter.
    final b = data.levels[52];
    final pb = await open(52);
    await play();
    for (final w in b.words.take(b.words.length - 2)) {
      await spell(tester, b.letters, w);
    }
    pb.hint();
    pb.hint();
    await settle(tester);
    await shot(tester, '03_board');

    // 4. Level complete.
    final c = data.levels[8];
    await open(8);
    await play();
    for (final w in c.words) {
      await spell(tester, c.letters, w);
    }
    await settle(tester, 1200);
    await shot(tester, '04_done');

    // 5. Night chapter, long words.
    final d = data.levels[70];
    await open(70);
    await play();
    for (final w in d.words.take(3)) {
      await spell(tester, d.letters, w);
    }
    await settle(tester);
    await shot(tester, '05_night');

    // 6. Chapters list.
    await open(47);
    await tester.tap(find.byKey(const Key('chapters')));
    await settle(tester);
    await shot(tester, '06_chapters');

    // 7. Home later in the game with the daily gift.
    await open(105);
    await shot(tester, '07_home_city');

    // 8. Mountains, six letters.
    final e = data.levels[90];
    await open(90);
    await play();
    for (final w in e.words.take(4)) {
      await spell(tester, e.letters, w);
    }
    await settle(tester);
    await shot(tester, '08_hills');

    await tester.pumpWidget(const SizedBox());
    await settle(tester, 300);
    debugDisableShadows = true;
  });
}
