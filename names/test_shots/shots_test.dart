// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:names/data/name_lists.dart';
import 'package:names/data/names.dart';
import 'package:names/main.dart';
import 'package:names/screens/match_screen.dart';
import 'package:names/screens/name_screen.dart';
import 'package:names/services/ai_service.dart';
import 'package:names/services/name_ai.dart';
import 'package:names/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
  }
  await cairo.load();
  await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

class Canned implements AiBackend {
  final String answer;
  Canned(this.answer);
  @override
  Future<String> complete(List<Map<String, String>> messages, {bool json = false}) async => answer;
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
    HttpOverrides.global = null;
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await loadFonts();
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    final db = NamesDb.parse(File('assets/data/names.json').readAsStringSync());

    // Live check of the AI look-up for names outside the list.
    await tester.runAsync(() async {
      for (final q in ['ريتاج', 'Elyas']) {
        try {
          final n = await NameAi(PollinationsBackend()).lookup(q);
          debugPrint('LIVE AI $q -> ${n?.ar} | ${n?.gender} | ${n?.meaningAr} | ${n?.meaningEn}');
        } catch (e) {
          debugPrint('LIVE AI $q FAILED $e');
        }
      }
    });

    for (final lang in ['ar', 'en']) {
      SharedPreferences.setMockInitialValues({
        'lang': lang,
        'theme': 1,
        'fav': ['ليان', 'محمد', 'جود', 'سلمان'],
      });
      final app = AppState(await SharedPreferences.getInstance());
      await tester.pumpWidget(RepaintBoundary(
        key: shotKey,
        child: NamesRoot(
          app: app,
          names: NamesStore.ready(db),
          ai: NameAi(Canned('{"known": false}')),
          checkUpdates: false,
        ),
      ));
      await settle(tester);
      final p = lang == 'ar' ? '' : 'en_';
      await shot(tester, '${p}01_home');

      await tester.enterText(find.byKey(const Key('search-field')), lang == 'ar' ? 'نور' : 'noor');
      await settle(tester, 600);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await shot(tester, '${p}02_results');

      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      for (final (i, name) in [(3, 'ليان'), (4, 'عبدالله')]) {
        final n = db.find(name);
        if (n == null) continue;
        nav.push(MaterialPageRoute(builder: (_) => NameScreen(name: n)));
        await settle(tester);
        await shot(tester, '${p}0${i}_${n.en.isEmpty ? i : n.en.toLowerCase()}');
        nav.pop();
        await settle(tester);
      }

      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      shell.go(1);
      await settle(tester);
      await shot(tester, '${p}05_browse');
      shell.go(2);
      await settle(tester);
      await shot(tester, '${p}06_suggest');
      nav.push(MaterialPageRoute(builder: (_) => MatchScreen(initial: lang == 'ar' ? 'سلطان' : 'Sultan', gender: 'm')));
      await settle(tester);
      await shot(tester, '${p}08_match');
      nav.pop();
      await settle(tester);
      nav.push(MaterialPageRoute(builder: (_) => ListScreen(list: nameLists.firstWhere((l) => l.id == 'flowers'), gender: 'f')));
      await settle(tester);
      await shot(tester, '${p}09_list');
      nav.pop();
      await settle(tester);
      shell.go(3);
      await settle(tester);
      await shot(tester, '${p}07_favorites');
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }
  });
}
