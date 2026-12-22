import 'dart:convert';
import 'dart:io';

import 'package:daftar/core/format.dart';
import 'package:daftar/data/ledger_db.dart';
import 'package:daftar/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers.dart';

void main() {
  late LedgerDb db;
  final day = DateTime(2026, 12, 10, 12).millisecondsSinceEpoch;
  const hour = 3600 * 1000;

  setUp(() async => db = await memoryDb());
  tearDown(() => db.close());

  test('balances follow credits and payments', () async {
    final id = await db.addCustomer(name: 'أبو محمد', phone: '0551234567', now: day);
    await db.addEntry(customerId: id, kind: EntryKind.credit, amount: 150 * unit, at: day);
    await db.addEntry(customerId: id, kind: EntryKind.credit, amount: 75500, at: day + hour);
    await db.addEntry(customerId: id, kind: EntryKind.payment, amount: 100 * unit, at: day + 2 * hour);
    final c = (await db.customer(id))!;
    expect(c.balance, 125500);
    expect(c.lastAt, day + 2 * hour);
    expect(await db.customerTotals(id), {'': (225500, 100000)});
    expect(await db.countEntries(id), 3);
  });

  test('a zero amount is refused', () async {
    final id = await db.addCustomer(name: 'x');
    expect(() => db.addEntry(customerId: id, kind: EntryKind.credit, amount: 0, at: day), throwsArgumentError);
  });

  test('editing, deleting and restoring an entry keep the balance right', () async {
    final id = await db.addCustomer(name: 'Ali', now: day);
    final e1 = await db.addEntry(customerId: id, kind: EntryKind.credit, amount: 50 * unit, at: day);
    await db.addEntry(customerId: id, kind: EntryKind.credit, amount: 20 * unit, at: day + hour);
    final lines = await db.entries(id, balances: (await db.customer(id))!.balances);
    final first = lines.last.entry;
    expect(first.id, e1);
    await db.updateEntry(first.copyWith(amount: 30 * unit));
    expect((await db.customer(id))!.balance, 50 * unit);
    final removed = await db.deleteEntry(e1);
    expect((await db.customer(id))!.balance, 20 * unit);
    await db.restoreEntry(removed!);
    expect((await db.customer(id))!.balance, 50 * unit);
    await db.updateEntry(removed.copyWith(kind: EntryKind.payment));
    expect((await db.customer(id))!.balance, -10 * unit);
  });

  test('statement lines carry the running balance across pages', () async {
    final id = await db.addCustomer(name: 'Page', now: day);
    for (var i = 0; i < 95; i++) {
      await db.addEntry(customerId: id, kind: i.isEven ? EntryKind.credit : EntryKind.payment, amount: (i + 1) * unit, at: day + i * hour);
    }
    final c = (await db.customer(id))!;
    final p1 = await db.entries(id, balances: c.balances);
    expect(p1.length, LedgerDb.pageSize);
    expect(p1.first.balanceAfter, c.balance);
    final p2 = await db.entries(id, balances: LedgerDb.nextBalances(c.balances, p1), offset: p1.length);
    final p3 = await db.entries(id, balances: LedgerDb.nextBalances(c.balances, [...p1, ...p2]), offset: p1.length + p2.length);
    final all = [...p1, ...p2, ...p3];
    expect(all.length, 95);
    // The oldest line's balance is just its own effect.
    expect(all.last.balanceAfter, all.last.entry.signed);
    for (var i = 0; i < all.length - 1; i++) {
      expect(all[i].balanceAfter - all[i].entry.signed, all[i + 1].balanceAfter);
    }
  });

  test('due date is kept while owing and cleared when settled', () async {
    final now = DateTime(2026, 12, 10, 9);
    final id = await db.addCustomer(name: 'Due', now: day);
    final due = DateTime(2026, 12, 5).millisecondsSinceEpoch;
    await db.addEntry(customerId: id, kind: EntryKind.credit, amount: 40 * unit, at: day, due: due);
    var c = (await db.customer(id))!;
    expect(c.due, due);
    expect(c.overdue(now), isTrue);
    expect(await db.countCustomers(filter: CustomerFilter.overdue, now: now), 1);
    await db.addEntry(customerId: id, kind: EntryKind.payment, amount: 40 * unit, at: day + hour);
    c = (await db.customer(id))!;
    expect(c.balance, 0);
    expect(c.due, isNull);
    expect(await db.countCustomers(filter: CustomerFilter.overdue, now: now), 0);
  });

  test('filters, sorting, search and paging', () async {
    final names = ['محمد العتيبي', 'أحمد', 'Sara', 'مؤسسة النور', 'خالد'];
    final ids = <int>[];
    for (var i = 0; i < names.length; i++) {
      ids.add(await db.addCustomer(name: names[i], phone: '05500000$i$i', now: day + i));
    }
    await db.addEntry(customerId: ids[0], kind: EntryKind.credit, amount: 300 * unit, at: day + 10 * hour);
    await db.addEntry(customerId: ids[1], kind: EntryKind.credit, amount: 900 * unit, at: day + 11 * hour);
    await db.addEntry(customerId: ids[2], kind: EntryKind.payment, amount: 50 * unit, at: day + 12 * hour);
    expect((await db.customers(filter: CustomerFilter.owing)).map((c) => c.id), [ids[1], ids[0]]);
    expect((await db.customers(filter: CustomerFilter.owing, sort: CustomerSort.highest)).first.id, ids[1]);
    expect(await db.countCustomers(filter: CustomerFilter.settled), 3);
    expect((await db.customers(sort: CustomerSort.recent)).first.id, ids[2]);
    // Hamza and alef forms match each other; phone digits match too.
    expect((await db.customers(query: 'احمد')).single.id, ids[1]);
    expect((await db.customers(query: 'موسسه')).single.id, ids[3]);
    expect((await db.customers(query: '٠٠٤٤')).single.id, ids[4]);
    expect((await db.customers(query: 'sara')).single.id, ids[2]);
    final page = await db.customers(sort: CustomerSort.name, limit: 2, offset: 2);
    expect(page.length, 2);
  });

  test('summary and month totals', () async {
    final now = DateTime(2026, 12, 20, 10);
    final a = await db.addCustomer(name: 'A', now: day);
    final b = await db.addCustomer(name: 'B', now: day);
    final c = await db.addCustomer(name: 'C', now: day);
    await db.addEntry(customerId: a, kind: EntryKind.credit, amount: 200 * unit, at: DateTime(2026, 11, 3).millisecondsSinceEpoch);
    await db.addEntry(customerId: a, kind: EntryKind.payment, amount: 50 * unit, at: DateTime(2026, 12, 2).millisecondsSinceEpoch);
    await db.addEntry(customerId: b, kind: EntryKind.credit, amount: 80 * unit, at: DateTime(2026, 12, 4).millisecondsSinceEpoch,
        due: DateTime(2026, 12, 15).millisecondsSinceEpoch);
    await db.addEntry(customerId: c, kind: EntryKind.payment, amount: 30 * unit, at: DateTime(2026, 12, 5).millisecondsSinceEpoch);
    final s = await db.summary(now: now);
    expect(s.owed, 230 * unit);
    expect(s.advance, 30 * unit);
    expect(s.customers, 3);
    expect(s.owing, 2);
    expect(s.overdue, 1);
    expect(s.monthGiven, 80 * unit);
    expect(s.monthCollected, 80 * unit);
    final nov = (await db.monthTotals(DateTime(2026, 11)))['']!;
    expect((nov.given, nov.collected, nov.entries), (200 * unit, 0, 1));
  });

  test('backup round trip restores everything and rejects junk', () async {
    final a = await db.addCustomer(name: 'Backup A', phone: '+971501234567', note: 'corner shop', now: day);
    await db.addEntry(customerId: a, kind: EntryKind.credit, amount: 1234, note: 'bread', at: day,
        due: DateTime(2027, 1, 1).millisecondsSinceEpoch);
    await db.addEntry(customerId: a, kind: EntryKind.payment, amount: 234, at: day + hour);
    final data = jsonDecode(jsonEncode(await db.exportData())) as Map<String, Object?>;
    expect(LedgerDb.inspect(data), (1, 2));

    final other = await memoryDb();
    addTearDown(other.close);
    await other.addCustomer(name: 'will be replaced');
    await other.importData(data);
    final restored = await other.customers();
    expect(restored.single.name, 'Backup A');
    expect(restored.single.balance, 1000);
    expect(restored.single.due, DateTime(2027, 1, 1).millisecondsSinceEpoch);
    expect((await other.customers(query: 'backup')).length, 1);

    expect(LedgerDb.inspect({'format': 'x'}), isNull);
    expect(LedgerDb.inspect([1, 2]), isNull);
    final orphan = {
      ...data,
      'entries': [
        {'id': 9, 'customer_id': 999, 'kind': 1, 'amount': 5, 'note': '', 'at': day, 'created': day}
      ],
    };
    expect(LedgerDb.inspect(orphan), isNull);
    expect(() => other.importData(orphan), throwsFormatException);
    expect((await other.customers()).single.name, 'Backup A');
  });

  test('deleting a customer removes their entries', () async {
    final a = await db.addCustomer(name: 'Gone', now: day);
    await db.addEntry(customerId: a, kind: EntryKind.credit, amount: 10 * unit, at: day);
    await db.deleteCustomer(a);
    expect(await db.customer(a), isNull);
    expect(await db.countEntries(a), 0);
  });

  group('other currencies', () {
    test('each currency keeps its own balance and they are never added', () async {
      final now = DateTime(2026, 12, 20, 10);
      final id = await db.addCustomer(name: 'Mixed', now: day);
      await db.addEntry(customerId: id, kind: EntryKind.credit, amount: 500 * unit, at: day);
      await db.addEntry(customerId: id, kind: EntryKind.credit, amount: 20 * unit, currency: 'USD', at: day + hour);
      await db.addEntry(customerId: id, kind: EntryKind.payment, amount: 5 * unit, currency: 'USD', at: day + 2 * hour);
      await db.addEntry(customerId: id, kind: EntryKind.payment, amount: 2500, currency: '#gold g', at: day + 3 * hour);
      final c = (await db.customer(id))!;
      expect(c.balance, 500 * unit);
      expect(c.others, {'#gold g': -2500, 'USD': 15 * unit});
      expect(c.open, [('', 500 * unit), ('#gold g', -2500), ('USD', 15 * unit)]);
      expect(c.lastAt, day + 3 * hour);
      expect(await db.customerTotals(id), {'': (500 * unit, 0), '#gold g': (0, 2500), 'USD': (20 * unit, 5 * unit)});
      expect(await db.usedCurrencies(), ['#gold g', 'USD']);

      final s = await db.summary(now: now);
      expect((s.owed, s.advance, s.owing), (500 * unit, 0, 1));
      expect((s.others['USD']!.owed, s.others['USD']!.advance, s.others['USD']!.monthCollected), (15 * unit, 0, 5 * unit));
      expect((s.others['#gold g']!.owed, s.others['#gold g']!.advance), (0, 2500));
      expect(s.monthCollected, 0);
      final m = await db.monthTotals(now);
      expect((m['USD']!.given, m['USD']!.collected, m['USD']!.entries), (20 * unit, 5 * unit, 2));
      expect((m['']!.given, m['']!.entries), (500 * unit, 1));
    });

    test('running balances follow the currency of each line, across pages', () async {
      final id = await db.addCustomer(name: 'Lines', now: day);
      const cur = ['', 'USD', 'YER'];
      for (var i = 0; i < 90; i++) {
        await db.addEntry(
          customerId: id,
          kind: i % 4 == 3 ? EntryKind.payment : EntryKind.credit,
          amount: (i + 1) * unit,
          currency: cur[i % 3],
          at: day + i * hour,
        );
      }
      final c = (await db.customer(id))!;
      final all = <EntryLine>[];
      while (all.length < 90) {
        all.addAll(await db.entries(id, balances: LedgerDb.nextBalances(c.balances, all), offset: all.length));
      }
      for (final k in cur) {
        final lines = all.where((l) => l.entry.currency == k).toList();
        expect(lines.first.balanceAfter, c.balanceIn(k));
        expect(lines.last.balanceAfter, lines.last.entry.signed);
        for (var i = 0; i < lines.length - 1; i++) {
          expect(lines[i].balanceAfter - lines[i].entry.signed, lines[i + 1].balanceAfter);
        }
      }
    });

    test('owing only in another currency still counts as owing, with its due date', () async {
      final now = DateTime(2026, 12, 20);
      final id = await db.addCustomer(name: 'Dollars', now: day);
      await db.addEntry(
          customerId: id, kind: EntryKind.credit, amount: 10 * unit, currency: 'USD', at: day, due: DateTime(2026, 12, 15).millisecondsSinceEpoch);
      await db.addCustomer(name: 'Nothing', now: day);
      var c = (await db.customer(id))!;
      expect((c.balance, c.owes, c.settled, c.overdue(now)), (0, true, false, true));
      expect((await db.customers(filter: CustomerFilter.owing)).single.others, {'USD': 10 * unit});
      expect(await db.countCustomers(filter: CustomerFilter.overdue, now: now), 1);
      expect(await db.countCustomers(filter: CustomerFilter.settled), 1);
      expect((await db.customers(sort: CustomerSort.highest)).first.id, id);
      final s = await db.summary(now: now);
      expect((s.owed, s.owing, s.overdue), (0, 1, 1));

      // Paying in riyals does not settle dollars.
      await db.addEntry(customerId: id, kind: EntryKind.payment, amount: 100 * unit, at: day + hour);
      c = (await db.customer(id))!;
      expect((c.balance, c.owes, c.due != null), (-100 * unit, true, true));
      await db.addEntry(customerId: id, kind: EntryKind.payment, amount: 10 * unit, currency: 'USD', at: day + 2 * hour);
      c = (await db.customer(id))!;
      expect((c.owes, c.inCredit, c.due), (false, true, null));
    });

    test('changing the currency of an entry moves it between balances; deleting clears it', () async {
      final id = await db.addCustomer(name: 'Move', now: day);
      final e = await db.addEntry(customerId: id, kind: EntryKind.credit, amount: 7 * unit, at: day);
      final entry = (await db.allEntries(id)).single;
      await db.updateEntry(entry.copyWith(currency: 'USD'));
      var c = (await db.customer(id))!;
      expect((c.balance, c.balanceIn('USD')), (0, 7 * unit));
      final removed = await db.deleteEntry(e);
      expect((await db.customer(id))!.others, isEmpty);
      await db.restoreEntry(removed!);
      c = (await db.customer(id))!;
      expect(c.balanceIn('USD'), 7 * unit);
      await db.deleteCustomer(id);
      expect(await db.usedCurrencies(), isEmpty);
    });

    test('backups carry currencies and settings', () async {
      final id = await db.addCustomer(name: 'B', now: day);
      await db.addEntry(customerId: id, kind: EntryKind.credit, amount: 3 * unit, at: day);
      // A book in one currency still opens in older versions of the app.
      expect((await db.exportData())['format'], LedgerDb.backupFormat);
      await db.addEntry(customerId: id, kind: EntryKind.credit, amount: 4 * unit, currency: 'USD', at: day + hour);
      final data = jsonDecode(jsonEncode(await db.exportData(country: 'YE', currencies: ['USD', '#x']))) as Map<String, Object?>;
      expect(data['format'], LedgerDb.backupFormat2);
      expect(data['country'], 'YE');
      expect(data['currencies'], ['USD', '#x']);
      expect(LedgerDb.inspect(data), (1, 2));

      final other = await memoryDb();
      addTearDown(other.close);
      await other.importData(data);
      final c = (await other.customers()).single;
      expect(c.balance, 3 * unit);
      expect(c.others, {'USD': 4 * unit});
      await other.importData(data);
      expect((await other.customers()).single.others, {'USD': 4 * unit});

      (data['entries'] as List).first['currency'] = 5;
      expect(LedgerDb.inspect(data), isNull);
    });
  });

  group('books made by version 1.1', () {
    test('a backup without currencies restores into the shop currency', () async {
      final data = {
        'format': 'daftar-backup',
        'version': 1,
        'at': '2026-12-12T10:00:00.000',
        'customers': [
          {'id': 4, 'name': 'قديم', 'phone': '', 'note': '', 'created': day, 'last_at': day, 'due': null}
        ],
        'entries': [
          {'id': 1, 'customer_id': 4, 'kind': 1, 'amount': 90500, 'note': '', 'at': day, 'created': day},
          {'id': 2, 'customer_id': 4, 'kind': 2, 'amount': 500, 'note': 'x', 'at': day + hour, 'created': day},
        ],
      };
      expect(LedgerDb.inspect(data), (1, 2));
      await db.importData(data);
      final c = (await db.customers()).single;
      expect((c.balance, c.lastAt), (90000, day + hour));
      expect(c.others, isEmpty);
    });

    test('the database file upgrades in place and keeps every record', () async {
      final dir = await Directory.systemTemp.createTemp('daftar');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/ledger.db';
      sqfliteFfiInit();
      // The exact tables of version 1.1.1.
      final old = await databaseFactoryFfiNoIsolate.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute('''CREATE TABLE customers(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            name_key TEXT NOT NULL DEFAULT '',
            phone TEXT NOT NULL DEFAULT '',
            note TEXT NOT NULL DEFAULT '',
            balance INTEGER NOT NULL DEFAULT 0,
            created INTEGER NOT NULL,
            last_at INTEGER NOT NULL,
            due INTEGER)''');
            await db.execute('''CREATE TABLE entries(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
            kind INTEGER NOT NULL,
            amount INTEGER NOT NULL,
            note TEXT NOT NULL DEFAULT '',
            at INTEGER NOT NULL,
            created INTEGER NOT NULL)''');
            await db.execute('CREATE INDEX entries_customer_at ON entries(customer_id, at DESC, id DESC)');
            await db.execute('CREATE INDEX entries_at ON entries(at)');
            await db.execute('CREATE INDEX customers_last ON customers(last_at DESC)');
            await db.execute('CREATE INDEX customers_balance ON customers(balance DESC)');
            await db.execute('CREATE INDEX customers_name ON customers(name_key)');
          },
        ),
      );
      final due = DateTime(2027, 1, 5).millisecondsSinceEpoch;
      for (var i = 1; i <= 30; i++) {
        await old.insert('customers', {'name': 'c$i', 'name_key': 'c$i', 'balance': i * 1000, 'created': day, 'last_at': day + i, 'due': due});
        await old.insert('entries', {'customer_id': i, 'kind': 1, 'amount': i * 1500, 'note': 'n$i', 'at': day + i - 1, 'created': day});
        await old.insert('entries', {'customer_id': i, 'kind': 2, 'amount': i * 500, 'at': day + i, 'created': day});
      }
      await old.close();

      final up = await LedgerDb.open(factory: databaseFactoryFfiNoIsolate, path: path);
      final list = await up.customers(sort: CustomerSort.highest, limit: 100);
      expect(list.length, 30);
      expect((list.first.name, list.first.balance, list.first.due), ('c30', 30000, due));
      expect(list.first.others, isEmpty);
      expect((await up.summary()).owed, List.generate(30, (i) => (i + 1) * 1000).reduce((a, b) => a + b));
      final lines = await up.entries(list.first.id, balances: list.first.balances);
      expect([for (final l in lines) (l.entry.amount, l.entry.currency, l.balanceAfter)], [(15000, '', 30000), (45000, '', 45000)]);
      // The upgraded book takes other currencies straight away.
      await up.addEntry(customerId: list.first.id, kind: EntryKind.credit, amount: 9 * unit, currency: 'USD', at: day + hour);
      final c = (await up.customer(list.first.id))!;
      expect(c.balance, 30000);
      expect(c.others, {'USD': 9 * unit});
      await up.close();

      final again = await LedgerDb.open(factory: databaseFactoryFfiNoIsolate, path: path);
      expect((await again.customer(list.first.id))!.others, {'USD': 9 * unit});
      await again.close();
    });
  });
}
