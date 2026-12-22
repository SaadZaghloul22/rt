import 'package:daftar/core/format.dart';
import 'package:daftar/core/links.dart';
import 'package:daftar/data/models.dart';
import 'package:daftar/main.dart';
import 'package:daftar/screens/lock_screen.dart';
import 'package:daftar/services/backup.dart';
import 'package:daftar/services/store_prompts.dart';
import 'package:daftar/state/app_state.dart';
import 'package:daftar/state/ledger.dart';
import 'package:daftar/widgets/ask_sheet.dart';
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

  testWidgets('record a credit in dollars next to riyals', (tester) async {
    final (app, ledger) = await start(tester);
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = await ledger.change((db) async {
      final id = await db.addCustomer(name: 'صالح');
      await db.addEntry(customerId: id, kind: EntryKind.credit, amount: 300 * unit, at: now - 1000);
      return id;
    });
    await settle(tester);
    await tester.tap(find.byKey(Key('customer-$id')));
    await settle(tester);

    await tester.tap(find.byKey(const Key('gave')));
    await settle(tester);
    // One currency: no choices to make, just a way to add another.
    expect(find.byKey(const Key('cur-own')), findsNothing);
    await tester.tap(find.byKey(const Key('add-currency')));
    await settle(tester);
    expect(find.byKey(const Key('currency-SAR')), findsNothing);
    await tester.tap(find.byKey(const Key('currency-USD')));
    await settle(tester);
    expect(app.extras, ['USD']);
    expect(tester.widget<ChoiceChip>(find.byKey(const Key('cur-USD'))).selected, isTrue);
    await tester.enterText(find.byKey(const Key('amount')), '20');
    await tester.tap(find.byKey(const Key('save-entry')));
    await settle(tester);
    var c = (await ledger.db.customer(id))!;
    expect(c.balance, 300 * unit);
    expect(c.others, {'USD': 20 * unit});
    expect(find.byKey(const Key('customer-balance')), findsOneWidget);
    expect(find.byKey(const Key('customer-balance-USD')), findsOneWidget);
    expect(find.text(r'20 $'), findsWidgets);

    // The full-balance shortcut follows the chosen currency.
    await tester.tap(find.byKey(const Key('got')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('cur-own')));
    await settle(tester, 3);
    await tester.tap(find.byKey(const Key('pay-all')));
    await tester.tap(find.byKey(const Key('save-entry')));
    await settle(tester);
    c = (await ledger.db.customer(id))!;
    expect(c.balance, 0);
    expect(c.others, {'USD': 20 * unit});

    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.byKey(const Key('total-owed-USD')), findsOneWidget);
    await tester.tap(find.byKey(const Key('reports-btn')));
    await settle(tester);
    expect(find.byKey(const Key('month-USD')), findsOneWidget);
  });

  testWidgets('a unit named by the owner, and the list in settings', (tester) async {
    final (app, ledger) = await start(tester);
    await tester.tap(find.byKey(const Key('settings-btn')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('currencies')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('settings-add-currency')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('currency-custom')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('custom-name')), 'جرام ذهب');
    await settle(tester, 2);
    await tester.tap(find.byKey(const Key('custom-save')));
    await settle(tester);
    expect(app.extras, ['#جرام ذهب']);
    expect(find.byKey(const Key('extra-#جرام ذهب')), findsOneWidget);
    await tester.tap(find.byKey(const Key('remove-#جرام ذهب')));
    await settle(tester, 4);
    expect(app.extras, isEmpty);

    // A currency already used as an extra one cannot become the shop's own.
    await ledger.change((db) async {
      final id = await db.addCustomer(name: 'x');
      await db.addEntry(customerId: id, kind: EntryKind.credit, amount: unit, currency: 'AED', at: 1);
    });
    await tester.tapAt(const Offset(200, 60));
    await settle(tester);
    await tester.tap(find.byKey(const Key('country')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('country-AE')));
    await settle(tester);
    expect(app.country.code, 'SA');
    await tester.tap(find.byKey(const Key('country')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('country-KW')));
    await settle(tester);
    expect(app.country.code, 'KW');
  });

  testWidgets('restoring a backup brings back its country and currencies', (tester) async {
    final (app, _) = await start(tester);
    await Backup.applySettings(app, {'country': 'YE', 'currencies': ['SAR', '#x', 5]});
    expect(app.country.code, 'YE');
    expect(app.extras, ['SAR', '#x']);
    await Backup.applySettings(app, {'version': 1});
    expect(app.country.code, 'YE');
  });

  testWidgets('the question card opens a ready message and closes for good', (tester) async {
    final (app, ledger) = await start(tester);
    await ledger.change((db) => db.addCustomer(name: 'x'));
    expect(find.byKey(const Key('ask-open')), findsNothing);
    StorePrompts.ask.value = true;
    await settle(tester);
    await tester.tap(find.byKey(const Key('ask-open')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('ask-send')));
    await settle(tester, 3);
    expect(find.text('اختر شيئًا أو اكتب ما تحتاجه'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ask_pdf')));
    await tester.enterText(find.byKey(const Key('ask-details')), 'خط أكبر');
    await settle(tester, 3);
    final state = tester.state<AskSheetState>(find.byType(AskSheet));
    final body = askText(app, state.topics, state.details.text);
    expect(body, contains('• كشف حساب PDF'));
    expect(body, contains('خط أكبر'));
    final mail = askMail('س', body);
    expect((mail.scheme, mail.path), ('mailto', developerEmail));
    expect(Uri.decodeComponent(mail.query), contains('خط أكبر'));
    await tester.tapAt(const Offset(200, 60));
    await settle(tester);
    await tester.tap(find.byKey(const Key('ask-close')));
    await settle(tester);
    expect(find.byKey(const Key('ask-open')), findsNothing);
  });

  test('the question waits for regular use and is asked once', () {
    final now = DateTime(2026, 12, 22, 12);
    bool ok(int launches, int days, {bool done = false}) =>
        StorePrompts.askAllowed(launches: launches, first: now.subtract(Duration(days: days)), done: done, now: now);
    expect(ok(3, 2), isTrue);
    expect(ok(2, 9), isFalse);
    expect(ok(9, 1), isFalse);
    expect(ok(9, 9, done: true), isFalse);
    expect(StorePrompts.askAllowed(launches: 9, done: false, now: now), isFalse);
  });
}
