import 'dart:convert';

import 'package:daftar/core/format.dart';
import 'package:daftar/data/ledger_db.dart';
import 'package:daftar/data/models.dart';
import 'package:daftar/main.dart';
import 'package:daftar/services/alerts.dart';
import 'package:daftar/services/messages.dart';
import 'package:daftar/state/app_state.dart';
import 'package:daftar/state/ledger.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:io';

import 'helpers.dart';

class FakePhone implements AlertsPhone {
  FakePhone({this.allowed = true});
  bool allowed;
  int asked = 0;
  final scheduled = <List<Alert>>[];
  @override
  Future<bool> allow() async {
    asked++;
    return allowed;
  }

  @override
  Future<void> schedule(List<Alert> alerts, String channel) async => scheduled.add(alerts);
}

const msgs = Messages(lang: 'ar', shop: 'بقالة الخير', symbol: 'ر.س', decimals: 2);

Future<void> settle(WidgetTester t, [int steps = 12]) async {
  for (var i = 0; i < steps; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    // real letters: the tests' own font is twice as wide
    TestWidgetsFlutterBinding.ensureInitialized();
    final cairo = FontLoader('Cairo');
    for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
    }
    await cairo.load();
    for (final l in ['ar', 'en', 'ur']) {
      await initializeDateFormatting(l);
    }
  });

  final day = DateTime(2027, 1, 10, 12).millisecondsSinceEpoch;

  /// Omar owes the shop 300; the shop owes Nour 1000 - 250 and 20 dollars, and paid Salam 40 in advance.
  Future<(LedgerDb, int, int, int)> book() async {
    final db = await memoryDb();
    final omar = await db.addCustomer(name: 'عمر', phone: '0551111111');
    final nour = await db.addCustomer(side: Side.supplier, name: 'مؤسسة النور', phone: '0552222222');
    final salam = await db.addCustomer(side: Side.supplier, name: 'سلام');
    await db.addEntry(customerId: omar, kind: EntryKind.credit, amount: 300 * unit, at: day, items: const [Item(name: 'أرز', price: 300000)]);
    await db.addEntry(customerId: nour, kind: EntryKind.credit, amount: 1000 * unit, at: day, due: DateTime(2027, 1, 20).millisecondsSinceEpoch, items: const [Item(name: 'كرتون', price: 1000000)]);
    await db.addEntry(customerId: nour, kind: EntryKind.payment, amount: 250 * unit, at: day + 1);
    await db.addEntry(customerId: nour, kind: EntryKind.credit, amount: 20 * unit, currency: 'USD', at: day + 2);
    await db.addEntry(customerId: salam, kind: EntryKind.payment, amount: 40 * unit, at: day + 3);
    return (db, omar, nour, salam);
  }

  test('customers and suppliers never mix', () async {
    final (db, omar, nour, salam) = await book();
    final now = DateTime(2027, 1, 12);
    final c = await db.summary(now: now), s = await db.summary(side: Side.supplier, now: now);
    expect((c.owed, c.advance, c.customers, c.owing, c.monthGiven, c.monthCollected), (300 * unit, 0, 1, 1, 300 * unit, 0));
    expect(c.others, isEmpty);
    expect((s.owed, s.advance, s.customers, s.owing, s.overdue), (750 * unit, 40 * unit, 2, 1, 0));
    expect((s.monthGiven, s.monthCollected), (1000 * unit, 290 * unit));
    expect(s.others['USD']!.owed, 20 * unit);
    expect((await db.summary(side: Side.supplier, now: DateTime(2027, 1, 21))).overdue, 1);
    expect((await db.customers()).map((x) => x.id), [omar]);
    expect((await db.customers(side: Side.supplier)).map((x) => x.id), [salam, nour]);
    expect((await db.customers(side: Side.supplier, filter: CustomerFilter.owing)).single.side, Side.supplier);
    expect(await db.customers(query: 'النور'), isEmpty);
    expect(await db.countCustomers(side: Side.supplier, query: 'النور'), 1);
    expect((await db.customersWithPhone()).map((x) => x.id), [omar], reason: 'messages to all customers never reach a supplier');
    expect((await db.usualItems()).map((i) => i.name), ['أرز']);
    expect((await db.usualItems(side: Side.supplier)).map((i) => i.name), ['كرتون']);
    expect((await db.withDue()).map((x) => x.id), [nour]);
    await db.close();
  });

  test('a backup keeps suppliers, and an older app refuses it', () async {
    final (db, _, nour, _) = await book();
    final data = jsonDecode(jsonEncode(await db.exportData(country: 'SA'))) as Map<String, Object?>;
    expect(data['format'], LedgerDb.backupFormat3);
    final other = await memoryDb();
    await other.importData(data);
    final s = await other.summary(side: Side.supplier, now: DateTime(2027, 1, 12));
    expect((s.owed, s.customers), (750 * unit, 2));
    expect((await other.customer(nour))!.dueDate, DateTime(2027, 1, 20));
    expect(LedgerDb.inspect({...data, 'customers': [{...((data['customers'] as List).first as Map), 'side': 7}], 'entries': []}), isNull);
    // without suppliers the file is the same as before
    final plain = await memoryDb();
    await plain.addCustomer(name: 'A');
    final old = await plain.exportData();
    expect(old['format'], LedgerDb.backupFormat);
    expect(((old['customers'] as List).single as Map).containsKey('side'), isFalse);
    for (final d in [db, other, plain]) {
      await d.close();
    }
  });

  test('a book from version 1.3 opens with everyone still a customer', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('daftar');
    final path = p.join(dir.path, 'ledger.db');
    final old = await databaseFactoryFfiNoIsolate.openDatabase(path,
        options: OpenDatabaseOptions(
            version: 3,
            onCreate: (db, _) async {
              await db.execute('''CREATE TABLE customers(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, name_key TEXT NOT NULL DEFAULT '',
                phone TEXT NOT NULL DEFAULT '', note TEXT NOT NULL DEFAULT '', balance INTEGER NOT NULL DEFAULT 0, created INTEGER NOT NULL, last_at INTEGER NOT NULL, due INTEGER, reminded INTEGER)''');
              await db.execute('''CREATE TABLE entries(id INTEGER PRIMARY KEY AUTOINCREMENT, customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
                kind INTEGER NOT NULL, amount INTEGER NOT NULL, note TEXT NOT NULL DEFAULT '', at INTEGER NOT NULL, created INTEGER NOT NULL, currency TEXT NOT NULL DEFAULT '')''');
              await db.execute('CREATE TABLE balances(customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE, currency TEXT NOT NULL, balance INTEGER NOT NULL, PRIMARY KEY (customer_id, currency)) WITHOUT ROWID');
              await db.execute('CREATE TABLE items(entry_id INTEGER NOT NULL REFERENCES entries(id) ON DELETE CASCADE, pos INTEGER NOT NULL, name TEXT NOT NULL, qty INTEGER NOT NULL, price INTEGER NOT NULL, PRIMARY KEY (entry_id, pos)) WITHOUT ROWID');
            }));
    for (var i = 1; i <= 50; i++) {
      await old.insert('customers', {'name': 'c$i', 'name_key': 'c$i', 'balance': i * 1000, 'created': day, 'last_at': day + i, 'due': i == 50 ? day : null});
      await old.insert('entries', {'customer_id': i, 'kind': 1, 'amount': i * 1000, 'at': day + i, 'created': day});
    }
    await old.close();
    final up = await LedgerDb.open(factory: databaseFactoryFfiNoIsolate, path: path);
    final s = await up.summary(now: DateTime(2027, 1, 12));
    expect((s.customers, s.owed, s.overdue), (50, 1275 * 1000, 1));
    expect((await up.summary(side: Side.supplier)).customers, 0);
    final n = await up.addCustomer(side: Side.supplier, name: 'مورد');
    await up.addEntry(customerId: n, kind: EntryKind.credit, amount: 5000, at: day);
    expect((await up.customers(side: Side.supplier)).single.balance, 5000);
    expect((await up.summary(now: DateTime(2027, 1, 12))).owed, 1275 * 1000);
    await up.close();
    await dir.delete(recursive: true);
  });

  test('messages to a supplier say who owes whom', () async {
    final (db, _, nour, salam) = await book();
    final n = (await db.customer(nour))!, s = (await db.customer(salam))!;
    final entries = await db.allEntries(nour);
    final bought = msgs.receipt(n, entries.first), paid = msgs.receipt(n, entries[1]);
    expect(bought, contains('سجّلنا مشتريات منك بالدَّين بمبلغ 1,000 ر.س'));
    expect(bought, contains('المتبقي لك علينا: 750 ر.س'));
    expect(paid, contains('دفعنا لك 250 ر.س'));
    for (final t in [bought, paid]) {
      expect(t, isNot(contains('رصيدك')));
    }
    expect(msgs.receipt(s, (await db.allEntries(salam)).single), contains('رصيد لنا عندك: 40 ر.س'));
    final st = msgs.statement(n, entries, totals: await db.customerTotals(nour), total: 3);
    expect(st, contains('المتبقي لك علينا: 750 ر.س'));
    expect(st, contains('إجمالي المشتريات: 1,000 ر.س'));
    await db.close();
  });

  test('alerts: the day before, the day itself and three days later, one a day', () async {
    final (db, omar, nour, _) = await book();
    await db.setDue(omar, DateTime(2027, 1, 20).millisecondsSinceEpoch);
    final list = await db.withDue();
    final plan = planAlerts(list, msgs, now: DateTime(2027, 1, 12, 10), minutes: 9 * 60);
    expect([for (final a in plan) a.at], [DateTime(2027, 1, 19, 9), DateTime(2027, 1, 20, 9), DateTime(2027, 1, 23, 9)]);
    expect(plan.first.title, 'مواعيد السداد (2)');
    expect(plan.first.body, 'غدًا موعد سداد عمر: 300 ر.س\nغدًا موعد سداد ما عليك لـ مؤسسة النور: 750 ر.س و20 \$');
    expect(plan.last.body, contains('فات موعد سداد ما عليك لـ مؤسسة النور'));
    // already past nine on the day before: only the next ones
    expect(planAlerts(list, msgs, now: DateTime(2027, 1, 19, 9, 1), minutes: 9 * 60).length, 2);
    expect(planAlerts(list, msgs, now: DateTime(2027, 2, 1), minutes: 9 * 60), isEmpty);
    final hidden = planAlerts(list, msgs, now: DateTime(2027, 1, 12), minutes: 9 * 60, private: true);
    expect(hidden.first.body, isNot(contains('عمر')));
    // paid in full: nothing left to say about it
    await db.addEntry(customerId: nour, kind: EntryKind.payment, amount: 750 * unit, at: day + 9);
    await db.addEntry(customerId: nour, kind: EntryKind.payment, amount: 20 * unit, currency: 'USD', at: day + 9);
    final after = planAlerts(await db.withDue(), msgs, now: DateTime(2027, 1, 12), minutes: 9 * 60);
    expect(after.every((a) => !a.body.contains('النور')), isTrue);
    expect(after.first.title, 'موعد سداد');
    final many = [for (var i = 0; i < 9; i++) Customer(id: i, name: 'n$i', balance: 1000, created: 0, lastAt: 0, due: DateTime(2027, 3, 1).millisecondsSinceEpoch)];
    expect(planAlerts(many, msgs, now: DateTime(2027, 1, 1), minutes: 0).first.body.split('\n').last, 'و3 غيرها');
    await db.close();
  });

  test('the phone is left alone until alerts are on, then follows the book', () async {
    final phone = alertsPhone = FakePhone();
    SharedPreferences.setMockInitialValues({'lang': 'ar', 'country': 'SA'});
    final app = AppState(await SharedPreferences.getInstance());
    final (db, _, nour, _) = await book();
    final ledger = Ledger(db), keeper = AlertsKeeper(app, ledger, wait: const Duration(days: 1));
    final now = DateTime(2027, 1, 12);
    await keeper.sync(now: now);
    expect(phone.scheduled, isEmpty);
    expect(await allowAlerts(app), isTrue);
    await keeper.sync(now: now);
    expect(phone.scheduled.single.length, 3);
    await keeper.sync(now: now);
    expect(phone.scheduled.length, 1, reason: 'nothing changed');
    await ledger.change((db) => db.setDue(nour, null));
    await keeper.sync(now: now);
    expect(phone.scheduled.last, isEmpty);
    await ledger.change((db) => db.setDue(nour, DateTime(2027, 1, 20).millisecondsSinceEpoch));
    await app.setAlertAt(18 * 60 + 30);
    await keeper.sync(now: now);
    expect(phone.scheduled.last.first.at, DateTime(2027, 1, 19, 18, 30));
    await app.setAlerts(false);
    await keeper.sync(now: now);
    expect(phone.scheduled.last, isEmpty);
    keeper.dispose();
    await db.close();
  });

  for (final lang in const ['ar', 'en', 'ur']) {
    testWidgets('$lang: add a supplier, buy on credit with a payment day, and pay', (tester) async {
      final phone = alertsPhone = FakePhone();
      SharedPreferences.setMockInitialValues({'lang': lang, 'country': 'SA'});
      final app = AppState(await SharedPreferences.getInstance());
      final ledger = Ledger(await memoryDb());
      await ledger.refresh();
      // a small phone with large text
      tester.view.physicalSize = const Size(880, 1760);
      tester.view.devicePixelRatio = 2.625;
      tester.platformDispatcher.textScaleFactorTestValue = 1.2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(DaftarRoot(app: app, ledger: ledger, checkUpdates: false));
      await settle(tester);
      await tester.tap(find.byKey(const Key('side_suppliers')));
      await settle(tester);
      await tester.ensureVisible(find.byKey(const Key('add-first')));
      await tester.tap(find.byKey(const Key('add-first')));
      await settle(tester);
      await tester.enterText(find.byKey(const Key('name')), 'النور');
      await tester.enterText(find.byKey(const Key('opening')), '100');
      await tester.ensureVisible(find.byKey(const Key('save-customer')));
      await tester.tap(find.byKey(const Key('save-customer')));
      await settle(tester);
      expect(find.byKey(const Key('remind')), findsNothing);
      await tester.tap(find.byKey(const Key('gave')));
      await settle(tester);
      await tester.enterText(find.byKey(const Key('amount')), '50');
      await tester.ensureVisible(find.byKey(const Key('due-week')));
      await tester.tap(find.byKey(const Key('due-week')));
      await tester.ensureVisible(find.byKey(const Key('save-entry')));
      await tester.tap(find.byKey(const Key('save-entry')));
      await settle(tester);
      expect((ledger.suppliers.owed, ledger.summary.owed), (150 * unit, 0));
      expect((phone.asked, app.alerts), (1, true));
      // change the day from the supplier's page, then take it off
      await tester.ensureVisible(find.byKey(const Key('set-due')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('set-due')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('set-due-month')));
      await settle(tester);
      final c = (await ledger.db.customers(side: Side.supplier)).single, today = dayStart(DateTime.now());
      expect(c.dueDate, DateTime(today.year, today.month + 1, today.day));
      expect(phone.asked, 1);
      // a purchase has no invoice of ours
      await tester.ensureVisible(find.byKey(const Key('got')));
      await tester.tap(find.byKey(const Key('got')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('pay-all')));
      await tester.ensureVisible(find.byKey(const Key('save-entry')));
      await tester.tap(find.byKey(const Key('save-entry')));
      await settle(tester);
      expect(ledger.suppliers.owed, 0);
      expect((await ledger.db.customers(side: Side.supplier)).single.due, isNull);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(BackButton));
      await settle(tester);
      // both halves at once: the net
      await ledger.change((db) async {
        final a = await db.addCustomer(name: 'Ali');
        await db.addEntry(customerId: a, kind: EntryKind.credit, amount: 100 * unit, at: day);
        await db.addEntry(customerId: c.id, kind: EntryKind.credit, amount: 130 * unit, at: day);
      });
      await settle(tester);
      expect(tester.widget<Text>(find.byKey(const Key('net'))).data, '−${app.amount(30 * unit)}');
      await tester.tap(find.byKey(const Key('side_customers')));
      await settle(tester);
      expect(find.text('Ali'), findsOneWidget);
      expect(find.text('النور'), findsNothing);
      expect(tester.widget<Text>(find.byKey(const Key('net'))).data, '−${app.amount(30 * unit)}');
      await tester.tap(find.byKey(const Key('reports-btn')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('side_suppliers')).last);
      await settle(tester);
      expect(find.text('النور'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await settle(tester, 80);
    });
  }

  testWidgets('alerts in the settings: refused, then allowed', (tester) async {
    final phone = alertsPhone = FakePhone(allowed: false);
    SharedPreferences.setMockInitialValues({'lang': 'ar', 'country': 'SA'});
    final app = AppState(await SharedPreferences.getInstance());
    final ledger = Ledger(await memoryDb());
    await ledger.refresh();
    await tester.pumpWidget(DaftarRoot(app: app, ledger: ledger, checkUpdates: false));
    await settle(tester);
    await tester.tap(find.byKey(const Key('settings-btn')));
    await settle(tester);
    await tester.scrollUntilVisible(find.byKey(const Key('alerts')), 200, scrollable: find.descendant(of: find.byKey(const Key('settings-list')), matching: find.byType(Scrollable)).first);
    await settle(tester);
    await tester.tap(find.byKey(const Key('alerts')));
    await settle(tester);
    expect(app.alerts, isFalse);
    expect(find.textContaining('لم تسمح بالإشعارات'), findsOneWidget);
    phone.allowed = true;
    await tester.tap(find.byKey(const Key('alerts')));
    await settle(tester, 80);
    expect(app.alerts, isTrue);
    expect(find.byKey(const Key('alert-time')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
