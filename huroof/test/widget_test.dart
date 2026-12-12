import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huroof/game/data.dart';
import 'package:huroof/game/progress.dart';
import 'package:huroof/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester t, [int steps = 10]) async {
  for (var i = 0; i < steps; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Drags across the wheel letters that spell [word].
Future<void> spell(WidgetTester t, String letters, String word) async {
  final used = <int>{};
  final idx = <int>[];
  for (final ch in word.split('')) {
    final i = List.generate(letters.length, (k) => k).firstWhere((k) => letters[k] == ch && !used.contains(k));
    used.add(i);
    idx.add(i);
  }
  final g = await t.startGesture(t.getCenter(find.byKey(Key('letter-${idx.first}'))));
  await t.pump();
  for (final i in idx.skip(1)) {
    final to = t.getCenter(find.byKey(Key('letter-$i')));
    await g.moveTo(to);
    await t.pump(const Duration(milliseconds: 30));
  }
  await g.up();
  await t.pump();
}

void main() {
  testWidgets('play the first level from the home screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final data = await tester.runAsync(GameData.load);
    final progress = Progress(await SharedPreferences.getInstance(), data!);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HuroofApp(progress: progress, checkUpdates: false));
    await settle(tester);
    expect(find.text('توصيل حروف'), findsWidgets);
    await tester.tap(find.byKey(const Key('play')));
    await settle(tester);
    expect(find.text('المستوى 1'), findsOneWidget);

    final l = data.levels.first;
    await spell(tester, l.letters, l.words.first);
    await settle(tester, 4);
    expect(progress.found, [l.words.first]);

    // A wrong word changes nothing.
    await spell(tester, l.letters, l.letters.substring(0, 3));
    await settle(tester, 6);
    expect(progress.found.length, lessThanOrEqualTo(2));

    for (final w in l.words.skip(1)) {
      await spell(tester, l.letters, w);
      await settle(tester, 3);
    }
    await settle(tester, 8);
    expect(find.byKey(const Key('done')), findsOneWidget);
    final coins = progress.coins;
    await tester.tap(find.byKey(const Key('next')));
    await settle(tester);
    expect(progress.level, 1);
    expect(progress.coins, coins + Progress.levelReward);
    expect(find.text('المستوى 2'), findsOneWidget);

    // A hint costs coins and shows a letter.
    await tester.tap(find.byKey(const Key('hint')));
    await settle(tester, 4);
    expect(progress.coins, coins + Progress.levelReward - Progress.hintCost);
    expect(progress.revealed.values.expand((e) => e).length, 1);
  });

  testWidgets('daily gift and chapters', (tester) async {
    SharedPreferences.setMockInitialValues({'level': 23});
    final data = await tester.runAsync(GameData.load);
    final progress = Progress(await SharedPreferences.getInstance(), data!);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HuroofApp(progress: progress, checkUpdates: false));
    await settle(tester);
    expect(find.text('الصحراء'), findsOneWidget);
    await tester.tap(find.byKey(const Key('gift')));
    await settle(tester);
    expect(progress.coins, Progress.startCoins + Progress.giftCoins);
    expect(find.byKey(const Key('gift')), findsNothing);
    await tester.tap(find.byKey(const Key('chapters')));
    await settle(tester);
    expect(find.text('الواحة'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });
}
