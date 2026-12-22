import 'dart:io';
import 'dart:math';

import 'package:fareeqen/game/game.dart';
import 'package:fareeqen/main.dart';
import 'package:fareeqen/widgets/stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<Category> load() => parseCategories(File('assets/data/questions.txt').readAsStringSync());

Future<void> settle(WidgetTester t, [int steps = 7]) async {
  for (var i = 0; i < steps; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final cairo = FontLoader('Cairo');
    for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
    }
    await cairo.load();
  });

  test('the bank is complete', () {
    final all = load();
    expect(all.length, 11);
    final ids = <String>{};
    for (final c in all) {
      for (var level = 1; level <= 3; level++) {
        expect(c.questions.where((q) => q.level == level).length, 8, reason: '${c.id} $level');
      }
      for (final q in c.questions) {
        expect(ids.add(q.id), isTrue);
        expect(q.text, isNotEmpty);
        expect(q.answer == null, c.id == 'tahadi', reason: q.text);
      }
    }
  });

  Future<Game> newGame([Random? r]) async => Game(
        teams: [Team('أ', Tones.teamA), Team('ب', Tones.teamB)],
        categories: load().take(4).toList(),
        picker: QuestionPicker(await SharedPreferences.getInstance(), r ?? Random(3)),
      );

  test('points, turns and doubling', () async {
    SharedPreferences.setMockInitialValues({});
    final g = await newGame();
    expect(g.cells.length, 12);
    final c = g.board[0][2];
    g.open(c);
    expect(g.useDouble(), isTrue);
    expect(g.useDouble(), isFalse, reason: 'once per question');
    expect(g.worth(c, 0), 600);
    expect(g.worth(c, 1), 300, reason: 'the other team gets the plain points');
    g.close(c, 0);
    expect(g.teams[0].score, 600);
    expect(g.turn, 1);
    g.close(c, 1);
    expect(g.teams[1].score, 0, reason: 'a closed cell pays once');
    final d = g.board[1][0];
    g.open(d);
    g.close(d, null);
    expect(g.turn, 0);
    g.open(g.board[1][1]);
    expect(g.useDouble(), isFalse, reason: 'once per game');
    for (final x in g.cells.where((x) => !x.done).toList()) {
      g.open(x);
      g.close(x, 1);
    }
    expect(g.over, isTrue);
    expect(g.winner, g.teams[1]);
  });

  test('questions do not repeat until a level runs out', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = load().first;
    final seen = <String>{};
    for (var i = 0; i < 8; i++) {
      final q = QuestionPicker(prefs, Random(i)).pick(c, 1);
      expect(seen.add(q.id), isTrue, reason: 'round $i');
      await QuestionPicker(prefs).markUsed(q);
    }
    expect(seen.contains(QuestionPicker(prefs, Random(9)).pick(c, 1).id), isTrue);
  });

  for (final (label, size) in [('phone', const Size(412, 915)), ('small phone', const Size(320, 568))]) {
    testWidgets('a whole game on a $label', (t) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(FareeqenApp(categories: load(), prefs: prefs, checkUpdates: false));
      await settle(t);
      await t.enterText(find.descendant(of: find.byKey(const Key('team-0')), matching: find.byType(TextField)), 'العيلة');
      await t.tap(find.byKey(const Key('start')));
      await settle(t);
      expect(find.text('العيلة'), findsOneWidget);

      var score = 0;
      var n = 0;
      for (final id in ['amthal', 'geo', 'alghaz', 'tahadi']) {
        for (var level = 1; level <= 3; level++) {
          final cell = find.byKey(Key('cell-$id-$level'));
          if (cell.evaluate().isEmpty) await t.scrollUntilVisible(cell, 100, scrollable: find.byType(Scrollable).first);
          await t.ensureVisible(cell);
          await t.pump();
          await t.tap(cell);
          await settle(t);
          if (n == 0) {
            await t.tap(find.byKey(const Key('double')));
            await settle(t, 2);
          }
          if (id != 'tahadi') {
            expect(find.byKey(const Key('answer')), findsNothing);
            await t.tap(find.byKey(const Key('show')));
            await settle(t, 2);
            expect(find.byKey(const Key('answer')), findsOneWidget);
          }
          await t.tap(find.byKey(const Key('to-0')));
          await settle(t);
          score += level * 100 * (n == 0 ? 2 : 1);
          n++;
          if (n < 12) expect(t.widget<Text>(find.byKey(const Key('score-0'))).data, '$score');
        }
      }
      expect(find.text('فريق العيلة كسب!'), findsOneWidget);
      final again = find.byKey(const Key('new-game'));
      if (again.evaluate().isEmpty) await t.scrollUntilVisible(again, 100, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(again);
      await t.pump();
      await t.tap(again);
      await settle(t);
      expect(find.byKey(const Key('start')), findsOneWidget);
    });
  }

  testWidgets('time runs out, and leaving a game asks first', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    t.view.physicalSize = const Size(824, 1830);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(FareeqenApp(categories: load(), prefs: prefs, checkUpdates: false));
    await settle(t);
    await t.tap(find.byKey(const Key('start')));
    await settle(t);
    await t.tap(find.byKey(const Key('cell-geo-2')));
    await settle(t);
    for (var i = 0; i < 47; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(t.widget<Text>(find.byKey(const Key('left'))).data, '0');
    expect(find.textContaining('الوقت خلص'), findsOneWidget);
    await t.tap(find.byKey(const Key('show')));
    await settle(t, 2);
    await t.tap(find.byKey(const Key('to-none')));
    await settle(t);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.text('نقفل اللعبة؟'), findsOneWidget);
    await t.tap(find.byKey(const Key('leave')));
    await settle(t);
    expect(find.byKey(const Key('start')), findsOneWidget);
  });
}
