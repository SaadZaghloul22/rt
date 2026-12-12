import 'dart:convert';
import 'dart:io';

import 'package:bills/data/tariff_store.dart';
import 'package:bills/data/tariffs.dart';
import 'package:bills/main.dart';
import 'package:bills/state/app_state.dart';
import 'package:bills/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final text = File('assets/data/tariffs.json').readAsStringSync();
  final book = TariffBook.parse(text);
  Region r(String id) => book.regions.firstWhere((x) => x.id == id);
  Bill bill(String region, String tariff, double kwh,
      {int days = 30, String? profile, String? fixed, Map<String, double> s = const {}, bool optVat = false, double? custom}) {
    final reg = r(region);
    return BillCalculator.compute(
      reg,
      reg.tariffs.firstWhere((t) => t.id == tariff),
      BillInput(kwh: kwh, days: days, profileId: profile, fixedId: fixed, surchargeRates: s, optionalVat: optVat, customFixed: custom),
    );
  }

  group('tariff book', () {
    test('parses every region with sources', () {
      expect(book.regions.length, greaterThanOrEqualTo(6));
      for (final reg in book.regions) {
        for (final t in reg.tariffs) {
          expect(t.source, startsWith('https://'), reason: t.id);
          for (final p in t.profiles) {
            expect(p.groups, isNotEmpty);
            expect(p.groups.last.max, isNull, reason: '${t.id} must cover any usage');
            for (final g in p.groups) {
              expect(g.slabs.last.to == null || g.max != null, isTrue, reason: '${t.id} last slab open');
            }
          }
        }
      }
    });

    test('rejects an empty book', () {
      expect(() => TariffBook.parse('{"regions": []}'), throwsFormatException);
    });

    test('picks the tariff in force by date', () {
      expect(r('sa').current(DateTime(2026, 12, 3))!.id, 'sa-2018');
      expect(r('sa').current(DateTime(2027, 1, 1))!.id, 'sa-2027-01');
      expect(r('eg').current(DateTime(2026, 9, 1))!.id, 'eg-2026-08');
      expect(r('eg').current(DateTime(2026, 5, 1))!.id, 'eg-2026-04');
      expect(r('sa').ordered(DateTime(2026, 12, 3)).first.id, 'sa-2018');
    });
  });

  group('Egypt matches the regulator sample bills', () {
    for (final (k, v) in [(50, 34.0), (100, 83.0), (200, 230.0), (300, 403.0), (400, 596.5), (1000, 2410.0), (2000, 5480.0)]) {
      test('$k kWh', () {
        final b = bill('eg', 'eg-2026-08', k.toDouble());
        expect(b.total, closeTo(v, .01));
        expect(b.vat, 0);
      });
    }

    test('warns before the whole bill is re-priced at 650', () {
      final b = bill('eg', 'eg-2026-08', 640);
      expect(b.toNext, closeTo(10, 1e-9));
      expect(b.nextRepricesAll, isTrue);
      expect(b.jump, closeTo(651 * 2.41 - (230 + 150 * 1.73 + 300 * 2.14), .01));
    });

    test('50 → 51 kWh only prices the extra unit higher', () {
      final b = bill('eg', 'eg-2026-08', 30);
      expect(b.toNext, closeTo(20, 1e-9));
      expect(b.nextRepricesAll, isFalse);
      expect(b.nextRate, .98);
    });

    test('exactly at a slab edge the next unit is already pricier', () {
      final b = bill('sa', 'sa-w-2027', 30, profile: 'ws', fixed: 'd20');
      expect(b.toNext, 0);
      expect(b.nextRate, 6);
      final e = bill('eg', 'eg-2026-08', 650);
      expect(e.toNext, 0);
      expect(e.nextRepricesAll, isTrue);
    });

    test('100 → 101 kWh re-prices', () {
      final b = bill('eg', 'eg-2026-08', 90);
      expect(b.nextRepricesAll, isTrue);
      expect(bill('eg', 'eg-2026-08', 101).total, closeTo(101 * 1.15, .001));
    });
  });

  group('Saudi Arabia', () {
    test('2027 tariff with breaker fee and VAT', () {
      final b = bill('sa', 'sa-2027-01', 7000, fixed: 'a20');
      expect(b.energy, closeTo(6000 * .21 + 1000 * .33, 1e-9));
      expect(b.fixed, 70);
      expect(b.total, closeTo((1590 + 70) * 1.15, 1e-9));
    });

    test('fixed charge is prorated by bill days', () {
      expect(bill('sa', 'sa-2027-01', 100, fixed: 'a300', days: 60).fixed, 200);
    });

    test('current tariff 18/30 halalas', () {
      final b = bill('sa', 'sa-2018', 6500);
      expect(b.energy, closeTo(6000 * .18 + 500 * .30, 1e-9));
      expect(b.toNext, isNull);
    });

    test('budget to kWh', () {
      final reg = r('sa');
      final t = reg.tariffs.firstWhere((x) => x.id == 'sa-2027-01');
      final k = BillCalculator.kwhForBudget(reg, t, const BillInput(kwh: 0, fixedId: 'a20'), 300);
      expect(k, ((300 / 1.15 - 70) / .21).floorToDouble());
    });
  });

  group('UAE', () {
    test('Dubai slabs, fuel surcharge, meter and VAT', () {
      final b = bill('ae-dxb', 'dxb-2022', 2500, fixed: 't1');
      expect(b.energy, closeTo(460 + 140, 1e-9));
      expect(b.surchargeTotal, closeTo(150, 1e-9));
      expect(b.total, closeTo((600 + 150 + 5) * 1.05, 1e-9));
    });

    test('editable fuel surcharge', () {
      expect(bill('ae-dxb', 'dxb-2022', 1000, s: {'fuel': .065}).surchargeTotal, closeTo(65, 1e-9));
    });

    test('Abu Dhabi daily allowance scales with days', () {
      final b = bill('ae-auh', 'auh-2025', 700, profile: 'exp-flat');
      expect(b.energy, closeTo(600 * .268 + 100 * .305, 1e-9));
      final b2 = bill('ae-auh', 'auh-2025', 700, profile: 'exp-flat', days: 31);
      expect(b2.energy, closeTo(620 * .268 + 80 * .305, 1e-9));
      expect(bill('ae-auh', 'auh-2025', 700, profile: 'nat-villa').lines.length, 1);
    });
  });

  group('water', () {
    test('Saudi 2027 matches the official 30 m³ example', () {
      final b = bill('sa', 'sa-w-2027', 30, profile: 'ws', fixed: 'd20');
      expect(b.energy, closeTo(45 + 22.5, 1e-9));
      expect(b.fixed, 30);
      expect(b.total, closeTo(112.125, 1e-9));
    });

    test('Saudi 2027 water only, bigger meter', () {
      final b = bill('sa', 'sa-w-2027', 50, profile: 'w', fixed: 'd65');
      expect(b.energy, closeTo(15 + 30 + 60 + 5 * 6, 1e-9));
      expect(b.fixed, 60);
    });

    test('custom fixed charge from the bill', () {
      expect(bill('sa', 'sa-w-2016', 10, profile: 'w', custom: 12.5).fixed, 12.5);
    });

    test('Sharjah: per gallon, surcharge and expat sewerage', () {
      final b = bill('ae-shj', 'shj-w', 7000, profile: 'exp');
      expect(b.energy, closeTo(250, 1e-9));
      expect(b.surchargeTotal, closeTo(35 + 105, 1e-9));
      expect(b.total, closeTo(390 * 1.05, 1e-9));
      expect(bill('ae-shj', 'shj-w', 7000, profile: 'nat').surchargeTotal, closeTo(35, 1e-9));
    });

    test('every region with water has a current water tariff', () {
      for (final reg in book.regions.where((x) => x.has(Utility.water))) {
        expect(reg.current(DateTime(2026, 12, 4), Utility.water)!.utility, Utility.water);
      }
      expect(r('eg').current(DateTime(2026, 12, 4), Utility.water), isNull);
    });
  });

  group('Gulf', () {
    test('Kuwait private housing', () => expect(bill('kw', 'kw-p', 3000, profile: 'private').total, closeTo(6, 1e-9)));
    test('Bahrain citizen slabs and optional VAT', () {
      expect(bill('bh', 'bh-p-2026', 6000, profile: 'citizen').total, closeTo(43, 1e-9));
      expect(bill('bh', 'bh-p-2026', 6000, profile: 'citizen', optVat: true).total, closeTo(47.3, 1e-9));
    });
    test('Oman primary account', () => expect(bill('om', 'om-p', 5000, profile: 'primary').total, closeTo(74, 1e-9)));
    test('Northern emirates: citizens flat, expats with surcharge', () {
      expect(bill('ae-north', 'ewe-res', 1000, profile: 'nat').total, closeTo(78.75, 1e-9));
      expect(bill('ae-north', 'ewe-res', 2500, profile: 'res').total, closeTo(725 * 1.05, 1e-9));
    });
  });

  test('parses Arabic digits', () {
    expect(parseNum('٤٥٠'), 450);
    expect(parseNum('1,250.5'), 1250.5);
    expect(parseNum('١٢٫٥'), 12.5);
    expect(parseNum('abc'), isNull);
  });

  group('tariff store', () {
    TariffBook withVersion(int v, String updated) {
      final j = jsonDecode(text) as Map<String, dynamic>;
      j['version'] = v;
      j['updated'] = updated;
      return TariffBook.parse(jsonEncode(j));
    }

    test('newer copy wins, older and broken ones are ignored', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final newer = jsonDecode(text) as Map<String, dynamic>..['version'] = 99;
      var answer = jsonEncode(newer);
      final store = TariffStore(prefs, fetcher: () async => answer);
      store.book = book;
      expect(await store.refresh(), isTrue);
      expect(store.book!.version, 99);
      expect(prefs.getString('tariffs_json'), isNotNull);

      answer = text; // version 1
      expect(await store.refresh(), isTrue);
      expect(store.book!.version, 99);

      answer = '{broken';
      expect(await store.refresh(), isFalse);
      expect(store.book!.version, 99);
      expect(TariffStore.newer(withVersion(2, '2026-01-01'), withVersion(1, '2027-01-01')), isTrue);
    });
  });

  testWidgets('enter usage and see the bill', (tester) async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    SharedPreferences.setMockInitialValues({'lang': 'ar', 'region': 'sa'});
    final app = AppState(await SharedPreferences.getInstance());
    await tester.pumpWidget(BillsRoot(app: app, tariffs: TariffStore.ready(book), checkUpdates: false));
    await tester.pump();
    final list = find.descendant(of: find.byKey(const Key('calc-list')), matching: find.byType(Scrollable)).first;
    expect(find.byKey(const Key('official-note')), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('kwh-field')), 200, scrollable: list);
    await tester.enterText(find.byKey(const Key('kwh-field')), '٧٠٠٠');
    await tester.pump();
    await tester.scrollUntilVisible(find.byKey(const Key('bill-card')), 300, scrollable: list);
    expect(find.byKey(const Key('bill-card')), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('compare-card')), 200, scrollable: list);
    expect(find.byKey(const Key('compare-card')), findsOneWidget);
    expect(app.kwhText, '٧٠٠٠');

    // Save, then the history tab lists it.
    await tester.scrollUntilVisible(find.byKey(const Key('save-btn')), 200, scrollable: list);
    await tester.tap(find.byKey(const Key('save-btn')));
    await tester.pump();
    expect(app.history.length, 1);
    tester.state<HomeShellState>(find.byType(HomeShell)).go(2);
    await tester.pump();
    expect(find.byKey(const Key('history-list')), findsOneWidget);

    // Appliances feed the calculator.
    app.addAppliance(const Appliance(kind: 'split_ac', watts: 1500, hours: 8, qty: 2));
    tester.state<HomeShellState>(find.byType(HomeShell)).go(1);
    await tester.pump();
    await tester.tap(find.byKey(const Key('use-in-calc')));
    await tester.pump();
    expect(app.kwhText, '720');

    tester.state<HomeShellState>(find.byType(HomeShell)).go(3);
    await tester.pump();
    expect(find.byKey(const Key('prices-list')), findsOneWidget);

    // Water.
    tester.state<HomeShellState>(find.byType(HomeShell)).go(0);
    await tester.pump();
    app.setUtility(Utility.water);
    app.setAmount(Utility.water, '30');
    await tester.pump();
    await tester.scrollUntilVisible(find.byKey(const Key('bill-card')), 300, scrollable: list);
    expect(find.byKey(const Key('bill-card')), findsOneWidget);
    app.setRegion('eg');
    await tester.pump();
    expect(find.byKey(const Key('bill-card')), findsNothing);
    app.setRegion('sa');
    app.setUtility(Utility.power);

    app.setLang('en');
    await tester.pump();
    tester.state<HomeShellState>(find.byType(HomeShell)).go(0);
    await tester.pump();
    expect(find.text('Electricity & Water Bill Calc'), findsWidgets);
  });
}
