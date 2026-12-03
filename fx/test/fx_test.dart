import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fx_convert/core/format.dart';
import 'package:fx_convert/core/fx_math.dart';
import 'package:fx_convert/data/currencies.dart';
import 'package:fx_convert/l10n/strings.dart';
import 'package:fx_convert/main.dart';
import 'package:fx_convert/services/store_prompts.dart';
import 'package:fx_convert/services/widget_sync.dart';
import 'package:fx_convert/state/alerts.dart';
import 'package:fx_convert/state/app_state.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const rates = {'SAR': 3.75, 'EGP': 50.0, 'INR': 88.0, 'AED': 3.6725, 'KWD': 0.31};

MockClient api({int status = 200}) => MockClient((r) async {
      if (status != 200) return http.Response('x', status);
      if (r.url.toString().contains('er-api')) {
        return http.Response(jsonEncode({'result': 'success', 'time_last_update_unix': 1795564951, 'rates': {...rates, 'USD': 1}}), 200);
      }
      if (r.url.toString().contains('gold-history')) {
        return http.Response(
            jsonEncode({
              'rows': [
                {'day': '2026-11-20', 'usdGram': 1, 'fx': {'EGP': 49.0, 'SAR': 3.75}},
                {'day': '2026-11-21', 'usdGram': 1, 'fx': {'EGP': 49.5, 'SAR': 3.75}},
                {'day': 'bad'},
              ]
            }),
            200);
      }
      return http.Response('nf', 404);
    });

void main() {
  group('math', () {
    test('cross rates through USD', () {
      expect(convert(375, 'SAR', 'USD', rates), closeTo(100, 1e-9));
      expect(convert(100, 'USD', 'EGP', rates), closeTo(5000, 1e-9));
      expect(convert(1000, 'SAR', 'EGP', rates), closeTo(13333.333, 1e-3));
      expect(convert(5, 'SAR', 'SAR', rates), 5);
      expect(convert(1, 'SAR', 'XXX', rates), isNull);
      expect(rate('KWD', 'EGP', rates), closeTo(50 / 0.31, 1e-9));
    });

    test('send quote: fee on top, margin lowers the rate', () {
      final q = sendQuote(amount: 1000, marketRate: 13.3333, fee: 15, marginPercent: 1);
      expect(q.appliedRate, closeTo(13.3333 * .99, 1e-9));
      expect(q.received, closeTo(1000 * 13.3333 * .99, 1e-6));
      expect(q.totalCost, 1015);
      expect(q.costVsMarket, closeTo(1015 - q.received / 13.3333, 1e-6));
      expect(q.effectiveRate, closeTo(q.received / 1015, 1e-9));
    });

    test('receive quote inverts send quote', () {
      final q = receiveQuote(target: 13200, marketRate: 13.3333, fee: 15, marginPercent: 1);
      final back = sendQuote(amount: q.sent, marketRate: 13.3333, fee: 15, marginPercent: 1);
      expect(back.received, closeTo(13200, 1e-6));
    });
  });

  group('data and texts', () {
    test('unique codes, defaults known, both languages complete', () {
      final codes = currencies.map((c) => c.code).toList();
      expect(codes.toSet().length, codes.length);
      for (final f in defaultFavorites) {
        expect(codes, contains(f));
      }
      expect(curOf('ZZZ').code, 'ZZZ');
      expect(texts['ar']!.keys.toSet(), texts['en']!.keys.toSet());
    });

    test('formatting and parsing', () {
      expect(fmt(1234.5), '1,234.50');
      expect(fmt(1234.5, 0), '1,235');
      expect(fmtRate(13.333333), '13.3333');
      expect(fmtRate(0.0123456), '0.01235');
      expect(parseNum('١٬٥٠٠٫٥'), 1500.5);
    });
  });

  group('service', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('fetch + cache + offline', () async {
      final prefs = await SharedPreferences.getInstance();
      final s = RatesService(prefs, client: api());
      final r = await s.fetch();
      expect(r.values['EGP'], 50);
      expect(RatesService(prefs, client: api(status: 404)).cached!.values['SAR'], 3.75);
      await expectLater(RatesService(prefs, client: api(status: 404)).fetch(), throwsException);
      final h = await s.history();
      expect(h.length, 2);
      expect(h.last.fx['EGP'], 49.5);
    });

    test('state: offline keeps last rates, favourites persist', () async {
      final prefs = await SharedPreferences.getInstance();
      await RatesService(prefs, client: api()).fetch();
      final a = AppState(prefs, RatesService(prefs, client: api(status: 500)));
      await a.refresh();
      expect(a.errorKey, 'err_offline');
      expect(a.rates!.values['INR'], 88);
      await a.toggleFavorite('KWD');
      await a.toggleFavorite('SAR');
      final b = AppState(prefs, RatesService(prefs));
      expect(b.isFavorite('KWD'), isTrue);
      expect(b.isFavorite('SAR'), isFalse);
      a.dispose();
      b.dispose();
    });
  });

  testWidgets('converter renders and swaps', (tester) async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    SharedPreferences.setMockInitialValues({'lang': 'en', 'from': 'SAR', 'to': 'EGP'});
    final prefs = await SharedPreferences.getInstance();
    final app = AppState(prefs, RatesService(prefs, client: api()))..autoRefresh = false;
    await tester.runAsync(() => app.refresh());
    await tester.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider.value(value: app), ChangeNotifierProvider.value(value: AlertController(prefs))],
      child: const FxApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('13,333.33', findRichText: true), findsWidgets);
    await tester.tap(find.byKey(const Key('swap')));
    await tester.pumpAndSettle();
    expect(app.from, 'EGP');
    expect(find.textContaining('75.00', findRichText: true), findsWidgets);
  });

  group('1.1 alerts and widget', () {
    test('alerts fire once on cross rates, then switch off', () {
      final list = [
        const RateAlert(id: 1, from: 'SAR', to: 'EGP', above: true, target: 13), // 13.33 now
        const RateAlert(id: 2, from: 'SAR', to: 'EGP', above: false, target: 13),
        const RateAlert(id: 3, from: 'USD', to: 'INR', above: false, target: 90), // 88
        const RateAlert(id: 4, from: 'USD', to: 'XXX', above: true, target: 1), // unknown currency
        const RateAlert(id: 5, from: 'USD', to: 'EGP', above: true, target: 1, enabled: false),
      ];
      final r = evaluateAlerts(list, rates);
      expect(r.fired.map((a) => a.id), [1, 3]);
      expect(r.updated.firstWhere((a) => a.id == 1).enabled, isFalse);
      expect(r.updated.firstWhere((a) => a.id == 1).firedRate, closeTo(50 / 3.75, 1e-9));
      expect(evaluateAlerts(r.updated, rates).fired, isEmpty);
    });

    test('alert json is validated; controller round trip', () async {
      expect(RateAlert.fromJson({'from': 'SAR', 'to': 'SAR', 'target': 1}), isNull);
      expect(RateAlert.fromJson({'from': 'SAR', 'to': 'EGP', 'target': -1}), isNull);
      SharedPreferences.setMockInitialValues({'fx_alerts_v1': 'bad'});
      final prefs = await SharedPreferences.getInstance();
      final c = AlertController(prefs);
      expect(c.alerts, isEmpty);
      await c.add(from: 'SAR', to: 'EGP', above: true, target: 14);
      await c.add(from: 'AED', to: 'INR', above: false, target: 23.5);
      expect(AlertController(prefs).alerts.map((a) => a.id), [1, 2]);
      await c.toggle(1, false);
      await c.remove(2);
      expect(c.anyEnabled, isFalse);
      expect((await c.check(rates)), isEmpty);
    });

    test('widget data: rate, inverse, change vs previous day', () async {
      await initializeDateFormatting('ar');
      await initializeDateFormatting('en');
      final r = Rates(rates, DateTime(2026, 11, 22, 1), DateTime(2026, 11, 22, 2));
      final h = [
        Day(DateTime(2026, 11, 20), {'EGP': 49.0, 'SAR': 3.75}),
        Day(DateTime(2026, 11, 21), {'EGP': 49.5, 'SAR': 3.75}),
      ];
      final d = WidgetSync.data(from: 'SAR', to: 'EGP', rates: r, lang: 'en', history: h)!;
      expect(d['w_rate'], '13.3333 EGP');
      expect(d['w_inv'], '1 EGP = 0.07500 SAR');
      expect(d['w_change'], '+1.01%'); // 50 / 49.5
      expect(d['w_dir'], 'up');
      expect(d['w_pair'], contains('SAR'));
      expect(WidgetSync.data(from: 'SAR', to: 'ZZZ', rates: r, lang: 'en'), isNull);
      expect(WidgetSync.data(from: 'SAR', to: 'EGP', rates: r, lang: 'ar', history: h)!['w_change'], '+1.01%');
    });

    test('notification texts exist in both languages', () {
      for (final k in ['n_up', 'n_body', 'ch_alerts', 'widget_tip', 'alerts', 'update_ready']) {
        expect(tx('ar', k), isNot(tx('en', k)), reason: k);
        expect(tx('en', k), isNot(k), reason: k);
      }
      expect(tx('en', 'n_up', {'a': 'USD', 'b': 'EGP'}), 'USD up against EGP');
    });

    test('review rules shared with the other apps', () {
      final now = DateTime(2026, 6, 1);
      expect(StorePrompts.reviewAllowed(launches: 3, first: now.subtract(const Duration(days: 3)), now: now), isTrue);
      expect(StorePrompts.reviewAllowed(launches: 1, first: now.subtract(const Duration(days: 30)), now: now), isFalse);
    });
  });
}
