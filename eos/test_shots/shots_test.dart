// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:eos_calc/core/eos_math.dart';
import 'package:eos_calc/main.dart';
import 'package:eos_calc/screens/calculator_screen.dart';
import 'package:eos_calc/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders the screens in Arabic and English at phone size → screenshots/*.png
Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
  }
  await cairo.load();
  await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  for (final p in ['/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf', '/usr/share/fonts/noto/NotoColorEmoji.ttf']) {
    final f = File(p);
    if (f.existsSync()) {
      await (FontLoader('NotoColorEmoji')..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
      break;
    }
  }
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
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await loadFonts();
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);

    for (final lang in ['ar', 'en']) {
      SharedPreferences.setMockInitialValues({'lang': lang, 'theme': 1, 'country': 'sa'});
      final prefs = await SharedPreferences.getInstance();
      final app = AppState(prefs);
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: ChangeNotifierProvider.value(value: app, child: const EosApp())));
      await settle(tester, 1000);
      final calc = tester.state<CalculatorScreenState>(find.byType(CalculatorScreen));
      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      calc.fill(country: Country.sa, w: 12500, s: DateTime(2017, 3, 1), e: DateTime(2026, 11, 30), lv: 18);
      await settle(tester);
      await tester.drag(find.byType(ListView).first, const Offset(0, 3000));
      await settle(tester);
      await shot(tester, '${lang}_01_form');
      calc.compute();
      await settle(tester, 1200);
      await shot(tester, '${lang}_02_result_sa');
      calc.fill(country: Country.kw, w: 650, s: DateTime(2016, 9, 1), e: DateTime(2026, 11, 30), lv: 10);
      await settle(tester, 1200);
      await shot(tester, '${lang}_03_result_kw');
      calc.fill(country: Country.ae, w: 8000, s: DateTime(2018, 1, 15), e: DateTime(2026, 11, 30), lv: 12);
      await settle(tester, 1200);
      await shot(tester, '${lang}_04_result_ae');
      await app.save(calc.result!);
      calc.fill(country: Country.sa, w: 12500, s: DateTime(2017, 3, 1), e: DateTime(2026, 11, 30), lv: 18);
      await settle(tester);
      await app.save(calc.result!);
      shell.go(1);
      await settle(tester);
      await shot(tester, '${lang}_05_history');
      shell.go(2);
      await settle(tester);
      await shot(tester, '${lang}_06_about');
      await app.setThemeMode(2);
      shell.go(0);
      await settle(tester);
      calc.fill(country: Country.qa, w: 9500, s: DateTime(2019, 2, 10), e: DateTime(2026, 11, 30));
      await settle(tester, 1200);
      await shot(tester, '${lang}_07_dark');
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }
  });
}
