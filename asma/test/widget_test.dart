import 'dart:io';

import 'package:asma/data/names.dart';
import 'package:asma/l10n/strings.dart';
import 'package:asma/main.dart';
import 'package:asma/screens/detail_screen.dart';
import 'package:asma/screens/quiz_screen.dart';
import 'package:asma/screens/settings_screen.dart';
import 'package:asma/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
  }
  await cairo.load();
  final amiri = FontLoader('Amiri');
  for (final w in ['400Regular', '700Bold']) {
    amiri.addFont(rootBundle.load('assets/fonts/Amiri_$w.ttf'));
  }
  await amiri.load();
}

void main() {
  final names = parseNames(File('assets/data/names.json').readAsStringSync());
  setUpAll(loadFonts);

  Future<AppState> start(WidgetTester tester, String lang, [Map<String, Object> extra = const {}]) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'lang': lang, 'theme': 1, ...extra});
    final app = AppState(await SharedPreferences.getInstance(), names);
    await tester.pumpWidget(AsmaRoot(app: app, checkUpdates: false));
    await tester.pump();
    return app;
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  testWidgets('browse, search, open a name, favorite and memorize it', (tester) async {
    final app = await start(tester, 'en');
    expect(find.byKey(const Key('today-card')), findsOneWidget);
    expect(find.text(app.today.ar), findsWidgets);

    await tester.enterText(find.byKey(const Key('search')), 'rahim');
    await tester.pump();
    expect(find.byKey(const Key('today-card')), findsNothing);
    expect(find.byKey(const Key('name-3')), findsOneWidget);
    expect(find.byKey(const Key('name-2')), findsNothing);

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.tap(find.byKey(const Key('name-3')));
    await tester.pumpAndSettle();
    expect(find.byType(DetailScreen), findsOneWidget);
    expect(find.text('The Especially Merciful'), findsWidgets);

    await tester.tap(find.byKey(const Key('detail-fav')));
    await tester.tap(find.byKey(const Key('learned-btn')));
    await tester.pump();
    expect(app.favorites, {3});
    expect(app.learned, {3});
    await back(tester);
    expect(find.text('1 of 99 memorized'), findsOneWidget);

    // Swipe through all names from the first one.
    await tester.enterText(find.byKey(const Key('search')), '');
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.tap(find.byKey(const Key('name-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('next')));
    await tester.pumpAndSettle();
    expect(find.text('2 / 99'), findsWidgets);
    await back(tester);

    tester.state<HomeShellState>(find.byType(HomeShell)).go(2);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('name-3')), findsOneWidget);
  });

  testWidgets('quiz: answer ten questions, see the score and the best one', (tester) async {
    final app = await start(tester, 'en');
    tester.state<HomeShellState>(find.byType(HomeShell)).go(1);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quiz-go')));
    await tester.pumpAndSettle();
    final quiz = tester.state<QuizScreenState>(find.byType(QuizScreen));
    for (var i = 0; i < AppState.quizLength; i++) {
      final q = quiz.questions![quiz.at];
      // the last one wrong
      final pick = i == AppState.quizLength - 1 ? (q.answer + 1) % 4 : q.answer;
      await tester.tap(find.byKey(Key('opt-$pick')));
      await tester.pump();
      expect(find.byKey(const Key('feedback')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('quiz-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quiz-next')));
      await tester.pumpAndSettle();
    }
    expect(find.text('You got 9 out of 10'), findsOneWidget);
    expect(app.best, 9);
    await tester.tap(find.byKey(const Key('quiz-again')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('quiz-question')), findsOneWidget);
  });

  testWidgets('every language: all screens lay out without overflow', (tester) async {
    for (final lang in appLangs) {
      final app = await start(tester, lang, {'fav': ['85', '3', '99', '1'], 'learned': ['1', '2']});
      expect(Directionality.of(tester.element(find.byType(HomeShell))), lang == 'ar' || lang == 'ur' ? TextDirection.rtl : TextDirection.ltr);
      expect(app.favorites.length, 4);

      // the longest name
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(MaterialPageRoute(builder: (_) => DetailScreen(list: app.names, index: 84)));
      await tester.pumpAndSettle();
      expect(find.text(app.names[84].meaning(lang)), findsWidgets);
      await back(tester);

      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      shell.go(1);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quiz-go')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('opt-0')));
      await tester.pumpAndSettle();
      shell.go(2);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('fav-list')), findsOneWidget);
      shell.go(0);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('about-list')));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text(texts[lang]!['about_list']!).last)).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings-btn')));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const Key('rate-app')), 300,
          scrollable: find.descendant(of: find.byKey(const Key('settings-list')), matching: find.byType(Scrollable)).first);
      await tester.pumpAndSettle();
      await back(tester);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }
  });
}
