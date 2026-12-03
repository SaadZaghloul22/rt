// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fx_convert/core/fx_math.dart';
import 'package:fx_convert/main.dart';
import 'package:fx_convert/state/alerts.dart';
import 'package:fx_convert/screens/remit_screen.dart';
import 'package:fx_convert/state/app_state.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders the screens with LIVE rates (CI has internet), Arabic and English → screenshots/*.png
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
    HttpOverrides.global = null;
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await loadFonts();
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);

    for (final lang in ['ar', 'en']) {
      SharedPreferences.setMockInitialValues({'lang': lang, 'theme': 1, 'from': 'SAR', 'to': 'EGP'});
      final prefs = await SharedPreferences.getInstance();
      final app = AppState(prefs, RatesService(prefs))..autoRefresh = false;
      await tester.runAsync(() async {
        await app.refresh();
        await app.loadHistory();
      });
      debugPrint('SHOTS $lang: rates=${app.rates?.values.length} hist=${app.history.length} err=${app.errorKey}');
      expect(app.rates, isNotNull);
      final alerts = AlertController(prefs);
      await tester.pumpWidget(RepaintBoundary(
        key: shotKey,
        child: MultiProvider(
          providers: [ChangeNotifierProvider.value(value: app), ChangeNotifierProvider.value(value: alerts)],
          child: const FxApp(),
        ),
      ));
      await settle(tester, 1200);
      await shot(tester, '${lang}_01_convert');
      await tester.drag(find.byType(ListView).first, const Offset(0, -700));
      await settle(tester);
      await shot(tester, '${lang}_02_convert_scrolled');
      await app.setPair('AED', 'INR');
      await tester.drag(find.byType(ListView).first, const Offset(0, 1500));
      await settle(tester);
      await shot(tester, '${lang}_03_convert_aed_inr');
      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      shell.go(1);
      await settle(tester);
      tester.state<RemitScreenState>(find.byType(RemitScreen)).setCorridor('SAR', 'PKR');
      await settle(tester);
      await shot(tester, '${lang}_04_remit');
      shell.go(2);
      await settle(tester);
      await shot(tester, '${lang}_05_rates');
      shell.go(3);
      await alerts.add(from: 'USD', to: 'EGP', above: true, target: (rate('USD', 'EGP', app.rates!.values)! * 1.02).roundToDouble());
      await alerts.add(from: 'SAR', to: 'INR', above: false, target: (rate('SAR', 'INR', app.rates!.values)! * .98).roundToDouble());
      await settle(tester);
      await shot(tester, '${lang}_06_alerts');
      await tester.tap(find.byKey(const Key('add-alert')));
      await settle(tester);
      await shot(tester, '${lang}_06b_alert_sheet');
      Navigator.of(tester.element(find.byKey(const Key('save-alert')))).pop();
      await settle(tester);
      shell.go(4);
      await settle(tester);
      await shot(tester, '${lang}_06c_settings');
      await app.setThemeMode(2);
      await app.setPair('SAR', 'EGP');
      shell.go(0);
      await settle(tester);
      await shot(tester, '${lang}_07_dark');
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      app.dispose();
    }
  });
}
