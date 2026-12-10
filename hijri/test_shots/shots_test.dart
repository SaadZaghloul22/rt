// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri_age/engine/calendar.dart';
import 'package:hijri_age/main.dart';
import 'package:hijri_age/screens/convert_screen.dart';
import 'package:hijri_age/screens/settings_screen.dart';
import 'package:hijri_age/state/app_state.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
  }
  await cairo.load();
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
    for (final l in appLangs) {
      await initializeDateFormatting(l);
    }
    await loadFonts();
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);

    for (final lang in appLangs) {
      SharedPreferences.setMockInitialValues({'lang': lang, 'theme': 1, 'birth': '1994-08-17', 'birth_h': false});
      final app = AppState(await SharedPreferences.getInstance());
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: HijriRoot(app: app, checkUpdates: false)));
      await settle(tester);
      final p = '${lang}_';
      final convert = tester.state<ConvertScreenState>(find.byType(ConvertScreen));
      convert.setGregorian(DateTime(2027, 2, 8));
      await settle(tester);
      await shot(tester, '${p}01_convert');

      final ramadan = toHijri(DateTime.now()).y + (toHijri(DateTime.now()).m >= 9 ? 1 : 0);
      convert.setHijri(HDate(ramadan, 10, 1));
      convert.setMode(false);
      await settle(tester);
      await shot(tester, '${p}02_hijri');

      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      shell.go(1);
      await settle(tester);
      await shot(tester, '${p}03_age');
      final list = find.descendant(of: find.byKey(const Key('age-list')), matching: find.byType(Scrollable)).first;
      await tester.drag(list, const Offset(0, -420));
      await settle(tester);
      await shot(tester, '${p}04_age_more');

      shell.go(2);
      await settle(tester);
      await shot(tester, '${p}05_calendar');
      shell.go(3);
      await settle(tester);
      await shot(tester, '${p}06_events');
      shell.go(0);
      await settle(tester);

      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
      await settle(tester);
      await shot(tester, '${p}07_settings');
      nav.pop();
      await settle(tester);

      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }
  });
}
