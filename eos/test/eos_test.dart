import 'package:eos_calc/core/eos_math.dart';
import 'package:eos_calc/core/format.dart';
import 'package:eos_calc/l10n/strings.dart';
import 'package:eos_calc/main.dart';
import 'package:eos_calc/screens/about_screen.dart';
import 'package:eos_calc/screens/calculator_screen.dart';
import 'package:eos_calc/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Service years(double y) => Service((y * 365).round());

void main() {
  group('Saudi (Art. 84/85/87)', () {
    test('8 years, 10,000, employer → 55,000', () {
      final g = saudi(monthlyWage: 10000, service: years(8), reason: Reason.employer);
      expect(g.firstPart, closeTo(25000, 1e-6));
      expect(g.secondPart, closeTo(30000, 1e-6));
      expect(g.amount, closeTo(55000, 1e-6));
    });

    test('resignation thresholds', () {
      double r(double y) => saudi(monthlyWage: 10000, service: years(y), reason: Reason.resignation).amount;
      expect(r(1.5), 0);
      expect(r(3), closeTo(15000 / 3, 1e-6));
      expect(r(5), closeTo(25000 / 3, 1e-6)); // exactly five years: one third
      expect(r(7), closeTo((25000 + 20000) * 2 / 3, 1e-6));
      expect(r(10), closeTo(75000, 1e-6));
      expect(saudi(monthlyWage: 10000, service: years(1.5), reason: Reason.resignation).notEligibleReason, 'sa_resign_under2');
    });

    test('article 87 full, article 80 and probation nothing', () {
      expect(saudi(monthlyWage: 9000, service: years(1), reason: Reason.article87).amount, closeTo(4500, 1e-6));
      expect(saudi(monthlyWage: 9000, service: years(6), reason: Reason.article80).amount, 0);
      expect(saudi(monthlyWage: 9000, service: years(0.2), reason: Reason.probation).amount, 0);
    });

    test('fractions of a year count', () {
      final g = saudi(monthlyWage: 12000, service: Service(365 + 182), reason: Reason.employer);
      expect(g.amount, closeTo(6000 * (547 / 365), 1e-6));
    });
  });

  group('UAE (Art. 51)', () {
    test('3 years on 5,000 basic → 10,500', () {
      expect(uae(basicWage: 5000, service: years(3), reason: Reason.employer).amount, closeTo(10500, 1e-6));
    });

    test('7 years on 6,000 → 33,000; resignation the same', () {
      expect(uae(basicWage: 6000, service: years(7), reason: Reason.employer).amount, closeTo(33000, 1e-6));
      expect(uae(basicWage: 6000, service: years(7), reason: Reason.resignation).amount, closeTo(33000, 1e-6));
    });

    test('under one year and probation: nothing', () {
      expect(uae(basicWage: 6000, service: years(0.9), reason: Reason.employer).notEligibleReason, 'ae_under1');
      expect(uae(basicWage: 6000, service: years(3), reason: Reason.probation).amount, 0);
    });

    test('capped at two years of wage', () {
      final g = uae(basicWage: 10000, service: years(30), reason: Reason.employer);
      expect(g.capped, isTrue);
      expect(g.amount, closeTo(240000, 1e-6));
    });
  });

  group('service and helpers', () {
    test('dates inclusive, excluded days removed', () {
      final s = serviceBetween(DateTime(2023, 1, 1), DateTime(2023, 12, 31));
      expect(s.totalDays, 365);
      expect(serviceBetween(DateTime(2023, 1, 1), DateTime(2023, 12, 31), excludedDays: 30).totalDays, 335);
      expect(serviceBetween(DateTime(2023, 1, 2), DateTime(2023, 1, 1)).totalDays, 0);
      final p = Service(365 * 2 + 45).parts;
      expect([p.years, p.months, p.days], [2, 1, 15]);
    });

    test('leave pay and number parsing', () {
      expect(leavePay(9000, 10), closeTo(3000, 1e-6));
      expect(leavePay(9000, 0), 0);
      expect(parseNum('١٢٬٥٠٠'), 12500);
      expect(parseNum('7,250.5'), 7250.5);
      expect(parseNum('abc'), isNull);
      expect(money(1234.5), '1,234.50');
    });

    test('every text exists in both languages', () {
      expect(texts['ar']!.keys.toSet(), texts['en']!.keys.toSet());
      for (final r in Reason.values) {
        expect(texts['ar']!.containsKey('r_${r.name}'), isTrue);
      }
    });
  });

  group('state', () {
    test('history persists, survives bad data', () async {
      SharedPreferences.setMockInitialValues({'history_v1': 'oops', 'lang': 'en'});
      final prefs = await SharedPreferences.getInstance();
      final a = AppState(prefs);
      expect(a.history, isEmpty);
      await a.save(Saved(
          id: 0, country: Country.ae, wage: 5000, start: DateTime(2020, 1, 1), end: DateTime(2023, 1, 1),
          reason: Reason.employer, excluded: 0, leaveDays: 10, savedAt: DateTime.now()));
      final b = AppState(prefs);
      expect(b.history.single.country, Country.ae);
      expect(b.history.single.leave, closeTo(5000 / 30 * 10, 1e-6));
      await b.remove(b.history.single.id);
      expect(b.history, isEmpty);
    });
  });

  testWidgets('calculator end to end (English)', (tester) async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('ar');
    SharedPreferences.setMockInitialValues({'lang': 'en', 'country': 'sa'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ChangeNotifierProvider(create: (_) => AppState(prefs), child: const EosApp()));
    await tester.pumpAndSettle();
    final calc = tester.state<CalculatorScreenState>(find.byType(CalculatorScreen));
    calc.fill(country: Country.sa, w: 10000, s: DateTime(2016, 1, 1), e: DateTime(2023, 12, 31));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('result-total')), findsOneWidget);
    expect(find.textContaining('55,'), findsWidgets);
    await tester.tap(find.byKey(const Key('lang')));
    await tester.pumpAndSettle();
    expect(find.text('حاسبة نهاية الخدمة'), findsWidgets);
  });

  testWidgets('about page lists official government sources and non-affiliation', (tester) async {
    SharedPreferences.setMockInitialValues({'lang': 'ar'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => AppState(prefs),
      child: const MaterialApp(home: AboutScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('src-src_ae2')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('hrsd.gov.sa'), findsOneWidget);
    expect(find.textContaining('uaelegislation.gov.ae'), findsOneWidget);
    expect(find.textContaining('u.ae/en'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('غير تابع لأي جهة حكومية'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('غير تابع لأي جهة حكومية'), findsOneWidget);
  });

  test('official source links are gov domains', () {
    for (final (_, url) in officialSources) {
      final host = Uri.parse(url).host;
      expect(host.endsWith('.gov.sa') || host.endsWith('.gov.ae') || host == 'u.ae', isTrue, reason: host);
    }
  });
}
