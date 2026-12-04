// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bills/data/tariff_store.dart';
import 'package:bills/data/tariffs.dart';
import 'package:bills/main.dart';
import 'package:bills/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
    final bytes = File(emoji).readAsBytesSync();
    await (FontLoader('NotoColorEmoji')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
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

  Future<void> scrollTo(WidgetTester t, Key key, {double alignment = .05}) async {
    final f = find.byKey(key);
    if (f.evaluate().isEmpty) return;
    await Scrollable.ensureVisible(f.evaluate().first, alignment: alignment);
    await settle(t, 400);
  }

  testWidgets('screenshots', (tester) async {
    HttpOverrides.global = null;
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await loadFonts();
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    final text = File('assets/data/tariffs.json').readAsStringSync();
    final book = TariffBook.parse(text);

    // Live check that the published tariff file is reachable and valid.
    await tester.runAsync(() async {
      try {
        final c = HttpClient();
        final req = await c.getUrl(Uri.parse(TariffStore.remoteUrl));
        final res = await req.close();
        final body = await res.transform(utf8.decoder).join();
        final remote = TariffBook.parse(body);
        debugPrint('LIVE TARIFFS ${res.statusCode} regions=${remote.regions.length} v=${remote.version}');
      } catch (e) {
        debugPrint('LIVE TARIFFS FAILED $e');
      }
    });

    final now = DateTime.now();
    final history = [
      for (final (i, k) in [(5, 1240.0), (4, 1980.0), (3, 2650.0), (2, 2410.0), (1, 1720.0), (0, 1100.0)])
        jsonEncode(SavedBill(
          at: DateTime(now.year, now.month - i, 2),
          regionId: 'sa',
          tariffId: 'sa-2018',
          kwh: k,
          total: k * .18 * 1.15 + 11.5,
        ).toJson()),
    ];
    final devices = [
      for (final a in const [
        Appliance(kind: 'split_ac', watts: 1500, hours: 8, qty: 3),
        Appliance(kind: 'fridge', watts: 150, hours: 24),
        Appliance(kind: 'heater', watts: 2000, hours: 2),
        Appliance(kind: 'washer', watts: 500, hours: 1),
        Appliance(kind: 'tv', watts: 100, hours: 5, qty: 2),
        Appliance(kind: 'lamp', watts: 10, hours: 6, qty: 12),
      ])
        jsonEncode(a.toJson()),
    ];

    for (final lang in ['ar', 'en']) {
      SharedPreferences.setMockInitialValues({
        'lang': lang,
        'theme': 1,
        'region': 'sa',
        'kwh': '1800',
        'history': history.reversed.toList(),
        'appliances': devices,
        'fixed_by_region': jsonEncode({'sa': 'a20', 'ae-dxb': 't1'}),
      });
      final app = AppState(await SharedPreferences.getInstance());
      await tester.pumpWidget(RepaintBoundary(
        key: shotKey,
        child: BillsRoot(app: app, tariffs: TariffStore.ready(book), checkUpdates: false),
      ));
      await settle(tester);
      final p = lang == 'ar' ? '' : 'en_';
      await shot(tester, '${p}01_calc');

      await scrollTo(tester, const Key('bill-card'));
      await shot(tester, '${p}02_bill');

      app.setRegion('eg');
      app.setKwh('640');
      await settle(tester);
      await scrollTo(tester, const Key('bill-card'), alignment: .02);
      await shot(tester, '${p}03_egypt');

      app.setRegion('ae-dxb');
      app.setKwh('2500');
      await settle(tester);
      await scrollTo(tester, const Key('bill-card'), alignment: .02);
      await shot(tester, '${p}04_dubai');

      app.setRegion('sa');
      app.setUtility(Utility.water);
      app.setAmount(Utility.water, '30');
      app.setTariff(AppState.key('sa', Utility.water), 'sa-w-2027');
      await settle(tester);
      await scrollTo(tester, const Key('bill-card'), alignment: .02);
      await shot(tester, '${p}08_water');
      app.setUtility(Utility.power);

      tester.state<ScrollableState>(find.descendant(of: find.byKey(const Key('calc-list')), matching: find.byType(Scrollable)).first).position.jumpTo(0);
      await settle(tester);
      await tester.tap(find.byKey(const Key('region-btn')));
      await settle(tester);
      await shot(tester, '${p}09_gulf');
      Navigator.of(tester.element(find.byKey(const Key('region-kw')))).pop();
      await settle(tester);

      app.setRegion('sa');
      app.setKwh('1800');
      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      shell.go(1);
      await settle(tester);
      await shot(tester, '${p}05_devices');
      shell.go(3);
      await settle(tester);
      await shot(tester, '${p}06_prices');
      shell.go(2);
      await settle(tester);
      await shot(tester, '${p}07_history');
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }
  });
}
