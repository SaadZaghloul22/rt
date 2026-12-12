import 'dart:convert';

import 'package:daftar/core/format.dart';
import 'package:daftar/data/ledger_db.dart';
import 'package:daftar/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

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
    expect(await db.customerTotals(id), (225500, 100000));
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
    final lines = await db.entries(id, balanceBefore: (await db.customer(id))!.balance);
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
    final p1 = await db.entries(id, balanceBefore: c.balance);
    expect(p1.length, LedgerDb.pageSize);
    expect(p1.first.balanceAfter, c.balance);
    final p2 = await db.entries(id, balanceBefore: LedgerDb.nextBalance(p1), offset: p1.length);
    final p3 = await db.entries(id, balanceBefore: LedgerDb.nextBalance(p2), offset: p1.length + p2.length);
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
    final nov = await db.monthTotals(DateTime(2026, 11));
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
}
