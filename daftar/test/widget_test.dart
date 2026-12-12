import 'package:daftar/core/format.dart';
import 'package:daftar/data/models.dart';
import 'package:daftar/main.dart';
import 'package:daftar/screens/lock_screen.dart';
import 'package:daftar/state/app_state.dart';
import 'package:daftar/state/ledger.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Future<void> settle(WidgetTester t, [int steps = 12]) async {
  for (var i = 0; i < steps; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<(AppState, Ledger)> start(WidgetTester tester, {Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues({'lang': 'ar', 'country': 'SA', ...prefs});
  final app = AppState(await SharedPreferences.getInstance());
  final ledger = Ledger(await memoryDb());
  await ledger.refresh();
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(DaftarRoot(app: app, ledger: ledger, checkUpdates: false));
  await settle(tester);
  return (app, ledger);
}

void main() {
  setUpAll(() async {
    for (final l in ['ar', 'en', 'ur']) {
      await initializeDateFormatting(l);
    }
  });

  testWidgets('add a customer, a credit and a payment', (tester) async {
    final (_, ledger) = await start(tester);
    expect(find.text('دفترك جاهز'), findsOneWidget);
    await tester.tap(find.byKey(const Key('add-first')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('name')), 'أبو سالم');
    await tester.enterText(find.byKey(const Key('phone')), '0551234567');
    await tester.enterText(find.byKey(const Key('opening')), '١٢٠');
    await tester.tap(find.byKey(const Key('save-customer')));
    await settle(tester);

    // The new customer's page opens with the earlier balance.
    expect(find.text('أبو سالم'), findsWidgets);
    expect(find.text('120 ر.س'), findsWidgets);

    await tester.tap(find.byKey(const Key('gave')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('amount')), '35.5');
    await tester.tap(find.byKey(const Key('due-week')));
    await tester.tap(find.byKey(const Key('save-entry')));
    await settle(tester);
    expect(ledger.summary.owed, 155500);
    expect(find.text('155.50 ر.س'), findsWidgets);

    await tester.tap(find.byKey(const Key('got')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('pay-all')));
    await tester.tap(find.byKey(const Key('save-entry')));
    await settle(tester);
    expect(ledger.summary.owed, 0);
    final c = (await ledger.db.customers()).single;
    expect(c.balance, 0);
    expect(c.due, isNull);

    // An empty amount is refused with a message.
    await tester.tap(find.byKey(const Key('gave')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('save-entry')));
    await settle(tester);
    expect(find.text('اكتب مبلغًا صحيحًا أكبر من صفر'), findsOneWidget);
  });

  testWidgets('home lists, filters and searches customers', (tester) async {
    final (_, ledger) = await start(tester, prefs: {'lang': 'en'});
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final (name, owe) in [('Omar', 50), ('Huda', 0), ('Kamal', 20)]) {
      await ledger.change((db) async {
        final id = await db.addCustomer(name: name);
        if (owe > 0) await db.addEntry(customerId: id, kind: EntryKind.credit, amount: owe * unit, at: now);
      });
    }
    await settle(tester);
    expect(find.text('SAR 70'), findsOneWidget);
    expect(find.text('Omar'), findsOneWidget);
    expect(find.text('Huda'), findsOneWidget);
    await tester.tap(find.byKey(const Key('filter-owing')));
    await settle(tester);
    expect(find.text('Huda'), findsNothing);
    expect(find.text('Kamal'), findsOneWidget);
    await tester.tap(find.byKey(const Key('filter-all')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('search')), 'kam');
    await settle(tester, 6);
    expect(find.text('Omar'), findsNothing);
    expect(find.text('Kamal'), findsOneWidget);
  });

  testWidgets('PIN lock asks for the code when set', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final tmp = AppState(await SharedPreferences.getInstance());
    await tmp.setPin('2580');
    final stored = (await SharedPreferences.getInstance()).getString('pin')!;
    await start(tester, prefs: {'pin': stored});
    expect(find.byType(LockScreen), findsOneWidget);
    for (final d in '1111'.split('')) {
      await tester.tap(find.byKey(Key('pin-$d')));
    }
    await settle(tester, 4);
    expect(find.text('رمز غير صحيح'), findsOneWidget);
    for (final d in '2580'.split('')) {
      await tester.tap(find.byKey(Key('pin-$d')));
    }
    await settle(tester, 4);
    expect(find.byType(LockScreen), findsNothing);
    expect(find.text('دفترك جاهز'), findsOneWidget);
  });

  testWidgets('settings switch the language', (tester) async {
    final (app, _) = await start(tester);
    await tester.tap(find.byKey(const Key('settings-btn')));
    await settle(tester);
    await tester.tap(find.text('English'));
    await settle(tester);
    expect(app.lang, 'en');
    expect(find.text('Settings'), findsOneWidget);
  });
}
