// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zakat/core/format.dart';
import 'package:zakat/data/countries.dart';
import 'package:zakat/main.dart';
import 'package:zakat/screens/result_screen.dart';
import 'package:zakat/screens/settings_screen.dart';
import 'package:zakat/state/app_state.dart';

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

/// Early-December 2026 market levels, for the store pictures only.
const xau = 3720.0, xag = 45.6;
const fx = {'EUR': 0.86, 'TRY': 42.5, 'IDR': 16600.0, 'PKR': 281.0, 'USD': 1.0};
const countryOf = {'ar': 'SA', 'en': 'US', 'ur': 'PK', 'id': 'ID', 'tr': 'TR', 'fr': 'FR'};

/// Typical zakat al-Fitr amounts announced in each place.
const fitrValue = {'SAR': 25.0, 'USD': 12.0, 'PKR': 300.0, 'IDR': 50000.0, 'TRY': 300.0, 'EUR': 9.0};

/// A rounded local amount for a dollar figure.
double local(double usd, String currency) {
  final r = pegs[currency] ?? fx[currency]!;
  final v = usd * r;
  final step = v >= 1e6 ? 10000 : (v >= 1e4 ? 100 : 10);
  return (v / step).round() * step.toDouble();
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
      final c = countryByCode(countryOf[lang]);
      final cur = c.currency;
      final now = DateTime.now();
      final saved = [
        for (final (days, net) in [(12, 46000.0), (366, 39500.0), (731, 31000.0)])
          {
            'at': now.subtract(Duration(days: days)).millisecondsSinceEpoch,
            'c': cur,
            'd': c.decimals,
            'n': local(net, cur),
            'z': local(net, cur) * 0.025,
            's': local(85 * xau / 31.1035, cur),
          },
      ];
      SharedPreferences.setMockInitialValues({
        'lang': lang,
        'country': c.code,
        'theme': 1,
        'quote_v1': jsonEncode({'xau': xau, 'xag': xag, 'at': now.toIso8601String(), 'fx': fx, 'fxAt': now.toIso8601String()}),
        'holdings': jsonEncode({
          'cash': local(3500, cur),
          'bank': local(21000, cur),
          'deposits': local(9000, cur),
          'stocks': local(6500, cur),
          'debts': local(2400, cur),
          'gs': {'21': 40.0, '24': 20.0},
          'gw': {'18': 45.0},
        }),
        'saved': [for (final s in saved) jsonEncode(s)],
        'people': 5,
        'per_person': fitrValue[cur]!,
        'rem_on': false,
        'rem_m': 9,
        'rem_d': 1,
      });
      final app = AppState(await SharedPreferences.getInstance());
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: ZakatRoot(app: app, checkUpdates: false)));
      await settle(tester);
      final p = '${lang}_';
      await shot(tester, '${p}01_calc');

      final list = find.descendant(of: find.byKey(const Key('calc-list')), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.byKey(const Key('gold-saved-24')), 500, scrollable: list);
      await tester.drag(list, const Offset(0, 160));
      await settle(tester, 300);
      await shot(tester, '${p}02_gold');

      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(MaterialPageRoute(builder: (_) => const ResultScreen()));
      await settle(tester);
      await shot(tester, '${p}03_result');
      nav.pop();
      await settle(tester);

      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      shell.go(1);
      await settle(tester);
      await shot(tester, '${p}04_fitr');

      shell.go(2);
      await settle(tester);
      await shot(tester, '${p}05_saved');

      shell.go(3);
      await settle(tester);
      await tester.tap(find.byKey(const PageStorageKey('learn-nisab')));
      await settle(tester);
      await shot(tester, '${p}06_learn');
      shell.go(0);
      await settle(tester);

      nav.push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
      await settle(tester);
      await shot(tester, '${p}07_settings');
      nav.pop();
      await settle(tester);

      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }
    setNumberLang('en');
  });
}
