import 'dart:convert';
import 'dart:io';

import 'package:daftar/core/format.dart';
import 'package:daftar/data/ledger_db.dart';
import 'package:daftar/data/models.dart';
import 'package:daftar/paper/paper.dart';
import 'package:daftar/services/documents.dart';
import 'package:daftar/services/messages.dart';
import 'package:daftar/services/phone.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers.dart';

const msgs = Messages(lang: 'ar', shop: 'بقالة الخير', symbol: 'ر.س', decimals: 2);

void main() {
  final day = DateTime(2026, 12, 10, 12).millisecondsSinceEpoch;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('ar');
    final cairo = FontLoader('Cairo');
    for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
    }
    await cairo.load();
  });

  test('item totals round to the currency', () {
    expect(const Item(name: 'a', qty: 1500, price: 2350).total(2), 3530); // 3.525 -> 3.53
    expect(const Item(name: 'a', qty: 3000, price: 1000).total(0), 3000);
    expect(const Item(name: 'a', qty: 333, price: 1000).total(3), 333);
    expect(const Item(name: 'a', qty: 250, price: 10500).total(0), 3000); // 2.625 -> 3
    expect(Item.sum(const [Item(name: 'a', price: 1250), Item(name: 'b', qty: 2000, price: 500)], 2), 2250);
  });

  test('items live and die with their entry', () async {
    final db = await memoryDb();
    addTearDown(db.close);
    final id = await db.addCustomer(name: 'x', now: day);
    const items = [Item(name: 'خبز', qty: 3000, price: 1000), Item(name: 'حليب', price: 6500)];
    final e1 = await db.addEntry(customerId: id, kind: EntryKind.credit, amount: 9500, at: day, items: items);
    await db.addEntry(customerId: id, kind: EntryKind.credit, amount: 1200, at: day + 1000, items: const [Item(name: 'خبز', price: 1200)]);
    await db.addEntry(customerId: id, kind: EntryKind.payment, amount: 5000, at: day + 2000);
    final all = await db.allEntries(id);
    expect(all.first.items, items);
    expect(all.last.items, isEmpty);
    expect((await db.allEntries(id, limit: 2)).map((e) => e.amount), [1200, 5000]);
    expect(await db.balanceAfter(all[1]), 10700);
    // The usual list has bread first (sold twice) at its latest price.
    expect(await db.usualItems(), const [Item(name: 'خبز', price: 1200), Item(name: 'حليب', price: 6500)]);

    // Undo brings the lines back; editing replaces them.
    final removed = (await db.deleteEntry(e1))!;
    expect((await db.db.query('items')).length, 1);
    await db.restoreEntry(removed);
    expect((await db.allEntries(id)).first.items, items);
    await db.updateEntry(removed.copyWith(amount: 6500, items: [items.last]));
    expect((await db.allEntries(id)).first.items, [items.last]);

    // A backup carries them, and one without them still restores.
    await db.markReminded(id, DateTime(2026, 12, 11));
    final data = jsonDecode(jsonEncode(await db.exportData())) as Map<String, Object?>;
    expect(LedgerDb.inspect(data), (1, 3));
    final other = await memoryDb();
    addTearDown(other.close);
    await other.importData(data);
    final c = (await other.customers()).single;
    expect((await other.allEntries(c.id)).first.items, [items.last]);
    expect(c.remindedOn(DateTime(2026, 12, 11, 20)), isTrue);
    expect(c.remindedOn(DateTime(2026, 12, 12)), isFalse);
    data.remove('items');
    await other.importData(data);
    expect((await other.allEntries(c.id)).first.items, isEmpty);
    data['items'] = [
      {'entry_id': 999, 'pos': 0, 'name': 'x', 'qty': 1, 'price': 1}
    ];
    expect(LedgerDb.inspect(data), isNull);
  });

  test('a book from version 1.2 opens with everything in place', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('daftar');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/ledger.db';
    final old = await databaseFactoryFfiNoIsolate.openDatabase(path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, _) async {
            await db.execute('''CREATE TABLE customers(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, name_key TEXT NOT NULL DEFAULT '',
              phone TEXT NOT NULL DEFAULT '', note TEXT NOT NULL DEFAULT '', balance INTEGER NOT NULL DEFAULT 0, created INTEGER NOT NULL,
              last_at INTEGER NOT NULL, due INTEGER)''');
            await db.execute('''CREATE TABLE entries(id INTEGER PRIMARY KEY AUTOINCREMENT, customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
              kind INTEGER NOT NULL, amount INTEGER NOT NULL, note TEXT NOT NULL DEFAULT '', at INTEGER NOT NULL, created INTEGER NOT NULL,
              currency TEXT NOT NULL DEFAULT '')''');
            await db.execute('''CREATE TABLE balances(customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE, currency TEXT NOT NULL,
              balance INTEGER NOT NULL, PRIMARY KEY (customer_id, currency)) WITHOUT ROWID''');
          },
        ));
    await old.insert('customers', {'id': 7, 'name': 'قديم', 'name_key': 'قديم', 'phone': '055', 'balance': 5000, 'created': day, 'last_at': day});
    await old.insert('entries', {'id': 3, 'customer_id': 7, 'kind': 1, 'amount': 5000, 'at': day, 'created': day});
    await old.close();

    final db = await LedgerDb.open(factory: databaseFactoryFfiNoIsolate, path: path);
    addTearDown(db.close);
    final c = (await db.customer(7))!;
    expect((c.name, c.balance, c.reminded), ('قديم', 5000, null));
    await db.addEntry(customerId: 7, kind: EntryKind.credit, amount: 1000, at: day + 1, items: const [Item(name: 'ماء', price: 1000)]);
    expect((await db.allEntries(7)).map((e) => e.items.length), [0, 1]);
    expect((await db.customer(7))!.balance, 6000);
  });

  test('the receipt lists the items', () {
    const c = Customer(id: 1, name: 'سعد', balance: 9500, created: 0, lastAt: 0);
    final e = Entry(id: 1, customerId: 1, kind: EntryKind.credit, amount: 9500, at: day, created: day, items: const [
      Item(name: 'خبز', qty: 3000, price: 1000),
      Item(name: '', price: 6500),
    ]);
    final text = msgs.receipt(c, e);
    expect(text, contains('• خبز × 3 = 3 ر.س'));
    expect(text, contains('• الصنف = 6.50 ر.س'));
    expect(msgs.personal('أهلًا {name}، عليك {amount} عند {shop}', c), 'أهلًا سعد، عليك 9.50 ر.س عند بقالة الخير');
  });

  test('contacts file escapes names and keeps numbers', () {
    final v = vcards(const [
      Customer(id: 1, name: 'محل; الأمل, فرع ٢', phone: '0551234567', created: 0, lastAt: 0),
      Customer(id: 2, name: 'Omar', phone: '+20100', created: 0, lastAt: 0),
    ], (c) => '+${waNumber(c.phone, '966')}');
    expect(RegExp('BEGIN:VCARD').allMatches(v).length, 2);
    expect(v, contains('FN:محل\\; الأمل\\, فرع ٢\r\n'));
    expect(v, contains('TEL;TYPE=CELL:+966551234567\r\n'));
  });

  test('file names are safe', () {
    expect(docFileName('كشف حساب: أبو/سعد؟'), 'كشف-حساب-أبو-سعد؟');
    expect(docFileName(' .:/ '), 'daftar');
  });

  testWidgets('a long statement fills several pages and becomes a readable PDF', (tester) async {
    await tester.runAsync(() async {
      final entries = [
        for (var i = 0; i < 120; i++)
          Entry(id: i + 1, customerId: 1, kind: i % 3 == 2 ? EntryKind.payment : EntryKind.credit, amount: 10 * unit, note: i.isEven ? 'مقاضي البيت' : '', at: day + i * 86400000, created: day),
      ];
      const c = Customer(id: 1, name: 'أبو فهد العتيبي', phone: '0551234567', balance: 500 * unit, created: 0, lastAt: 0);
      const docs = Documents(msgs, shopInfo: 'الرياض، حي النخيل • 0112223333');
      // 80 credits and 40 payments shown: 400 of the 500 owed, so 100 was there before.
      final doc = docs.statement(c, entries, totals: const {'': (1000 * unit, 500 * unit)}, total: 200, now: DateTime(2026, 12, 31));
      expect(doc.pageCount, inInclusiveRange(3, 6));
      final pdf = await doc.pdf(scale: 1.2);
      final text = latin1.decode(pdf);
      expect(text, startsWith('%PDF-1.4'));
      expect(text, contains('/Count ${doc.pageCount}'));
      // Every object is where the index says it is.
      final at = int.parse(RegExp(r'startxref\n(\d+)').firstMatch(text)![1]!);
      final table = text.substring(at).split('\n');
      expect(table.first, 'xref');
      for (var id = 1; id <= 3 + doc.pageCount * 3; id++) {
        final offset = int.parse(table[id + 2].substring(0, 10));
        expect(text.substring(offset, offset + '$id 0 obj'.length), '$id 0 obj');
      }

      final e = Entry(id: 57, customerId: 1, kind: EntryKind.credit, amount: 100 * unit, at: day, created: day, items: const [Item(name: 'أرز', qty: 2000, price: 45500), Item(name: 'ماء', price: 9000)]);
      final invoice = docs.invoice(c, e, after: 500 * unit);
      expect(invoice.pageCount, 1);
      expect(invoice.usedHeight(0), lessThan(PaperDoc.height));
      expect((await invoice.png(0, scale: 1)).length, greaterThan(2000));
      // Three hundred lines do not break the page.
      final long = docs.invoice(c, e.copyWith(items: [for (var i = 0; i < 300; i++) Item(name: 'صنف $i', price: 1000)]), after: 0);
      expect(long.pageCount, greaterThan(5));
    });
  });
}
