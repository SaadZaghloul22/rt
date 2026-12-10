// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:asma/data/names.dart';
import 'package:asma/main.dart';
import 'package:asma/screens/detail_screen.dart';
import 'package:asma/screens/quiz_screen.dart';
import 'package:asma/screens/settings_screen.dart';
import 'package:asma/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
  await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  const emoji = '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf';
  if (File(emoji).existsSync()) {
    await (FontLoader('NotoColorEmoji')..addFont(Future.value(ByteData.sublistView(File(emoji).readAsBytesSync())))).load();
  }
}

void main() {
  const size = Size(412, 915);
  const ratio = 2.625;
  final shotKey = GlobalKey();
  final names = parseNames(File('assets/data/names.json').readAsStringSync());

  Future<void> settle(WidgetTester t, [int ms = 800]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t, 500);
    await t.runAsync(() async {
      final ro = shotKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: ratio);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('screenshots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('screenshots', (tester) async {
    await loadFonts();
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);

    for (final lang in appLangs) {
      SharedPreferences.setMockInitialValues({
        'lang': lang,
        'theme': 1,
        'fav': ['2', '3', '17', '18', '35', '45', '82', '93'],
        'learned': [for (var i = 1; i <= 23; i++) '$i'],
        'best': 9,
        'quiz_fav': false,
      });
      final app = AppState(await SharedPreferences.getInstance(), names);
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: AsmaRoot(app: app, checkUpdates: false)));
      await settle(tester);
      final p = '${lang}_';
      await shot(tester, '${p}01_names');

      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(MaterialPageRoute(builder: (_) => DetailScreen(list: app.names, index: 1)));
      await settle(tester);
      await shot(tester, '${p}02_detail');
      nav.pop();
      await settle(tester);
      nav.push(MaterialPageRoute(builder: (_) => DetailScreen(list: app.names, index: 92)));
      await settle(tester);
      await shot(tester, '${p}03_detail');
      nav.pop();
      await settle(tester);

      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      shell.go(1);
      await settle(tester);
      await shot(tester, '${p}04_quiz');
      await tester.tap(find.byKey(const Key('quiz-go')));
      await settle(tester);
      final quiz = tester.state<QuizScreenState>(find.byType(QuizScreen));
      await tester.tap(find.byKey(Key('opt-${quiz.questions![0].answer}')));
      await settle(tester);
      await shot(tester, '${p}05_question');
      for (var i = 0; i < AppState.quizLength; i++) {
        if (quiz.chosen == null) {
          final q = quiz.questions![quiz.at];
          await tester.tap(find.byKey(Key('opt-${i == 4 ? (q.answer + 1) % 4 : q.answer}')));
          await settle(tester, 200);
        }
        quiz.next();
        await settle(tester, 200);
      }
      await shot(tester, '${p}06_result');

      shell.go(2);
      await settle(tester);
      await shot(tester, '${p}07_favorites');
      shell.go(0);
      await settle(tester);

      nav.push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
      await settle(tester);
      await shot(tester, '${p}08_settings');
      nav.pop();
      await settle(tester);

      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }
  });
}
