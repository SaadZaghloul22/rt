import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lahja/data/dialects.dart';
import 'package:lahja/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<Dialect> load() => parseDialects(File('assets/data/dialects.txt').readAsStringSync());

Future<void> settle(WidgetTester t, [int steps = 8]) async {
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

  test('every dialect has enough well-formed questions', () {
    final all = load();
    expect(all.length, 12);
    expect(all.map((d) => d.id).toSet().length, all.length);
    for (final d in all) {
      expect(d.questions.length, greaterThanOrEqualTo(12), reason: d.id);
      expect(d.questions.map((q) => q.word).toSet().length, d.questions.length, reason: 'repeated word in ${d.id}');
      for (final q in d.questions) {
        expect(q.options.toSet().length, 4, reason: q.word);
        expect(q.options.where((o) => o == q.answer).length, 1, reason: q.word);
        expect(q.options.every((o) => o.isNotEmpty), isTrue, reason: q.word);
      }
    }
  });

  test('a round has ten different questions and counts only first answers', () {
    for (final d in load()) {
      final quiz = Quiz(d, Random(7));
      expect(quiz.questions.length, Quiz.length);
      expect(quiz.questions.map((q) => q.word).toSet().length, Quiz.length);
      var steps = 0;
      do {
        final right = quiz.current.options.indexOf(quiz.current.answer);
        if (steps == 0) {
          expect(quiz.pick((right + 1) % 4), isFalse);
          quiz.pick(right);
          expect(quiz.score, 0, reason: 'a second try must not count');
        } else {
          expect(quiz.pick(right), isTrue);
        }
        steps++;
      } while (quiz.next());
      expect(steps, Quiz.length);
      expect(quiz.percent, 90);
    }
  });

  test('every score has its own verdict', () {
    final d = load().first;
    final titles = [0, 20, 40, 50, 60, 70, 80, 90, 100].map((p) => verdict(d, p).title).toSet();
    expect(titles.length, 5);
  });

  for (final (label, size) in [('phone', const Size(412, 915)), ('small phone', const Size(320, 568))]) {
    testWidgets('play a full round on a $label', (t) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final all = load();
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(LahjaApp(dialects: all, prefs: prefs, checkUpdates: false));
      await settle(t);

      final saidi = all.firstWhere((d) => d.id == 'saidi');
      final card = find.byKey(const Key('dialect-saidi'));
      await t.ensureVisible(card);
      await t.tap(card);
      await settle(t);
      for (var i = 0; i < Quiz.length; i++) {
        final word = t.widget<Text>(find.byKey(const Key('word'))).data!;
        final answer = find.text(saidi.questions.firstWhere((q) => q.word == word).answer);
        if (answer.evaluate().isEmpty) await t.scrollUntilVisible(answer, 80, scrollable: find.byType(Scrollable).first);
        await t.ensureVisible(answer);
        await t.pump();
        await t.tap(answer);
        await settle(t, 3);
        expect(find.text('صح عليك!'), findsOneWidget);
        await t.tap(find.byKey(const Key('next')));
        await settle(t, 4);
      }
      expect(t.widget<Text>(find.byKey(const Key('percent'))).data, '100%');
      expect(find.text('صعيدي أصلي'), findsOneWidget);
      expect(prefs.getInt('best_saidi'), 100);

      final others = find.byKey(const Key('others'));
      if (others.evaluate().isEmpty) await t.scrollUntilVisible(others, 120, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(others);
      await t.pump();
      await t.tap(others);
      await settle(t);
      expect(find.text('أحسن نتيجة 100%'), findsOneWidget);
    });
  }
}
