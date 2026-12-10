import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zakat/core/format.dart';
import 'package:zakat/data/countries.dart';
import 'package:zakat/engine/zakat.dart';
import 'package:zakat/main.dart';
import 'package:zakat/screens/result_screen.dart';
import 'package:zakat/screens/settings_screen.dart';
import 'package:zakat/state/app_state.dart';

/// 1 g of 24K gold = 375 SAR, 1 g of silver = 3.75 SAR (USD/SAR is pegged at 3.75).
Map<String, Object> seed(String lang, {String country = 'SA'}) => {
      'lang': lang,
      'country': country,
      'theme': 1,
      'quote_v1': jsonEncode({
        'xau': 3110.35,
        'xag': 31.1035,
        'at': DateTime.now().toIso8601String(),
        'fx': {'EUR': 0.9, 'TRY': 40.0, 'IDR': 16000.0, 'PKR': 280.0, 'EGP': 50.0},
        'fxAt': DateTime.now().toIso8601String(),
      }),
    };

Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
  }
  await cairo.load();
}

void main() {
  setUpAll(() async {
    for (final l in appLangs) {
      await initializeDateFormatting(l);
    }
    await loadFonts();
  });

  Future<AppState> start(WidgetTester tester, String lang, {String country = 'SA'}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(seed(lang, country: country));
    final app = AppState(await SharedPreferences.getInstance());
    await tester.pumpWidget(ZakatRoot(app: app, checkUpdates: false));
    await tester.pump();
    return app;
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  /// Scrolls [key] into the middle of the list, lets the scroll finish, then taps it.
  Future<void> tapInList(WidgetTester tester, String key, String list) async {
    final f = find.byKey(Key(key));
    await tester.scrollUntilVisible(f, 300, scrollable: find.descendant(of: find.byKey(Key(list)), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(tester.element(f), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Finder scrollable(String key) => find.descendant(of: find.byKey(Key(key)), matching: find.byType(Scrollable)).first;

  testWidgets('enter wealth, get zakat, save it', (tester) async {
    final app = await start(tester, 'en');
    expect(find.text('375.00 SAR'), findsOneWidget); // gold gram
    expect(find.text('31,875.00 SAR'), findsOneWidget); // 85 g nisab

    // Below the nisab: no zakat.
    await tester.enterText(find.byKey(const Key('f-cash')), '20000');
    await tester.pump();
    expect(app.result!.due, isFalse);

    await tester.enterText(find.byKey(const Key('f-cash')), '40,000');
    await tester.enterText(find.byKey(const Key('f-bank')), '10000');
    await tester.pump(const Duration(milliseconds: 500));
    expect(app.holdings.cash, 40000);
    expect(app.result!.zakat, closeTo(1250, 1e-9));

    // Close the keyboard first, or the focused field scrolls itself back into view.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tapInList(tester, 'calc-btn', 'calc-list');
    expect(find.byType(ResultScreen), findsOneWidget);
    expect(find.text('1,250.00 SAR'), findsOneWidget);
    expect(find.text('50,000.00 SAR'), findsWidgets);

    await tapInList(tester, 'save-btn', 'result-list');
    expect(app.saved.length, 1);
    expect(app.saved.first.zakat, closeTo(1250, 1e-9));

    // Saved list.
    await back(tester);
    tester.state<HomeShellState>(find.byType(HomeShell)).go(2);
    await tester.pumpAndSettle();
    expect(find.text('1,250.00 SAR'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('gold by karat, jewelry view and silver nisab', (tester) async {
    final app = await start(tester, 'en');
    final list = scrollable('calc-list');
    await tester.scrollUntilVisible(find.byKey(const Key('gold-saved-21')), 300, scrollable: list);
    await tester.enterText(find.byKey(const Key('gold-saved-21')), '100');
    await tester.scrollUntilVisible(find.byKey(const Key('gold-worn-18')), 300, scrollable: list);
    await tester.enterText(find.byKey(const Key('gold-worn-18')), '40');
    await tester.pump();
    // 87.5 + 30 = 117.5 g pure × 375
    expect(app.result!.net, closeTo(117.5 * 375, 1e-6));
    app.setJewelry(false);
    expect(app.result!.net, closeTo(87.5 * 375, 1e-6));
    expect(app.result!.due, isTrue);

    app.clearHoldings();
    await tester.pump();
    app.setField('cash', 5000);
    expect(app.result!.due, isFalse); // gold nisab 31,875
    app.setBasis(NisabBasis.silver);
    expect(app.result!.nisab, closeTo(595 * 3.75, 1e-9));
    expect(app.result!.due, isTrue);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('prices typed by hand replace the live ones', (tester) async {
    final app = await start(tester, 'en');
    await tester.tap(find.byKey(const Key('edit-prices')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('manual-gold')), '400');
    await tester.enterText(find.byKey(const Key('manual-silver')), '4.5');
    await tester.tap(find.byKey(const Key('manual-save')));
    await tester.pumpAndSettle();
    expect(app.manual, isTrue);
    expect(app.prices!.gold24, 400);
    expect(find.text('400.00 SAR'), findsOneWidget);
    expect(find.text('34,000.00 SAR'), findsOneWidget); // 85 × 400

    // Typed prices belong to their currency only.
    app.setCountry(countryByCode('AE'));
    expect(app.manual, isFalse);

    // An empty or zero price is refused.
    app.setCountry(countryByCode('SA'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('edit-prices')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('manual-gold')), '0');
    await tester.tap(find.byKey(const Key('manual-save')));
    await tester.pumpAndSettle();
    expect(app.prices!.gold24, 400);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('zakat al-Fitr', (tester) async {
    final app = await start(tester, 'en');
    tester.state<HomeShellState>(find.byType(HomeShell)).go(1);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('people-plus')));
    await tester.tap(find.byKey(const Key('people-plus')));
    await tester.pump();
    expect(app.people, 3);
    await tester.enterText(find.byKey(const Key('per-person')), '25');
    await tester.pump();
    expect(find.text('7.5 kg'), findsOneWidget);
    expect(find.text('or 75.00 SAR'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('every language: all screens lay out without overflow', (tester) async {
    for (final lang in appLangs) {
      final country = const {'ar': 'SA', 'en': 'AE', 'ur': 'PK', 'id': 'ID', 'tr': 'TR', 'fr': 'FR'}[lang]!;
      final app = await start(tester, lang, country: country);
      expect(Directionality.of(tester.element(find.byType(HomeShell))), lang == 'ar' || lang == 'ur' ? TextDirection.rtl : TextDirection.ltr);
      app.setField('cash', 10000000);
      app.setGold(false, 21, 50);
      await tester.pump();
      expect(app.result, isNotNull, reason: lang);

      await tapInList(tester, 'calc-btn', 'calc-list');
      expect(find.byType(ResultScreen), findsOneWidget);
      app.save(app.result!);
      await back(tester);

      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      for (final i in [1, 2, 3, 0]) {
        shell.go(i);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const Key('settings-btn')));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const Key('rate-app')), 300, scrollable: scrollable('settings-list'));
      await tester.pumpAndSettle();
      await back(tester);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }
    setNumberLang('en');
  });

  test('every country has a currency the app can price', () {
    for (final c in countries) {
      expect(c.names.length, 6, reason: c.code);
      expect(c.currency.length, 3, reason: c.code);
    }
  });
}
