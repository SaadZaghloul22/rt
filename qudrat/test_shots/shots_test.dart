// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qudrat/main.dart';
import 'package:qudrat/quiz/generators.dart';
import 'package:qudrat/screens/session_screen.dart';
import 'package:qudrat/state/app_state.dart';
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

    final now = DateTime.now();
    String day(int back) {
      final d = now.subtract(Duration(days: back));
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }

    for (final lang in ['ar', 'en']) {
      final g = Gen(Random(11), lang);
      final mistakes = [g.make('fractions'), g.make('cmpVariable'), g.make('pythagoras'), g.make('median')];
      SharedPreferences.setMockInitialValues({
        'lang': lang,
        'theme': 1,
        'stats': jsonEncode({
          'percentOf': [14, 12], 'fractions': [10, 6], 'ratio': [8, 7], 'work': [6, 3], 'linear': [12, 11], 'system': [7, 5],
          'pythagoras': [9, 8], 'circle': [6, 4], 'median': [5, 2], 'probability': [6, 5], 'cmpVariable': [9, 4], 'cmpPercent': [7, 6],
        }),
        'days': [day(0), day(1), day(2), day(3), day(4)],
        'today': day(0),
        'today_count': 14,
        'best_test': 85,
        'mistakes': [for (final m in mistakes) jsonEncode(m.toJson())],
      });
      final app = AppState(await SharedPreferences.getInstance());
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: QudratRoot(app: app, checkUpdates: false)));
      await settle(tester);
      final p = lang == 'ar' ? '' : 'en_';
      await shot(tester, '${p}01_home');

      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      Future<SessionScreenState> open(List<String> ks, int seed, {bool test = false}) async {
        final qs = buildSession(Random(seed), lang, test ? 20 : 10, kindsList: ks);
        nav.push(MaterialPageRoute(
          builder: (_) => SessionScreen(questions: qs, title: tx(lang, test ? 'quick_test' : 's_${qs.first.section}'), timeLimit: test ? const Duration(minutes: 20) : null),
        ));
        await settle(tester);
        return tester.state<SessionScreenState>(find.byType(SessionScreen));
      }

      var s = await open(['percentChange'], 3);
      await tester.tap(find.byKey(Key('opt-${s.q.answer}')));
      await settle(tester);
      await shot(tester, '${p}02_correct');
      nav.pop();
      await settle(tester);

      s = await open(['pythagoras'], 5);
      await tester.tap(find.byKey(Key('opt-${(s.q.answer + 1) % 4}')));
      await settle(tester);
      await shot(tester, '${p}03_wrong');
      nav.pop();
      await settle(tester);

      s = await open(['cmpVariable'], 8);
      await shot(tester, '${p}04_compare');
      nav.pop();
      await settle(tester);

      s = await open([for (final k in kinds.values) ...k], 21, test: true);
      await tester.tap(find.byKey(const Key('opt-2')));
      await tester.pump(const Duration(seconds: 47));
      await settle(tester);
      await shot(tester, '${p}05_test');
      s.finish();
      await settle(tester);
      nav.pop();
      await settle(tester);

      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      shell.go(2);
      await settle(tester);
      await shot(tester, '${p}06_stats');
      shell.go(1);
      await settle(tester);
      await shot(tester, '${p}07_mistakes');
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }
  });
}

String tx(String lang, String key) => {'quick_test': lang == 'ar' ? 'اختبار تجريبي' : 'Practice test'}[key] ?? (lang == 'ar' ? 'تدريب' : 'Practice');
