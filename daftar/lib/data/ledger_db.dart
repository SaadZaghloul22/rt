import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/format.dart';
import 'models.dart';

/// The whole ledger lives in one SQLite file on the phone.
/// Each customer row carries its balance, so lists and totals never sum all entries;
/// the balance is recomputed from that customer's entries inside the same transaction as every change.
/// `customers.balance` is in the shop's own currency; the `balances` table holds the other currencies.
/// Amounts in different currencies are never added together.
class LedgerDb {
  final Database db;
  LedgerDb._(this.db);

  static const pageSize = 40;
  static const backupFormat = 'daftar-backup';

  /// Used once a book has other currencies, so versions of the app that do not know about them
  /// refuse the file instead of adding dollars to riyals.
  static const backupFormat2 = 'daftar-backup-2';

  /// Used once a book has suppliers, so an older version does not take them for customers.
  static const backupFormat3 = 'daftar-backup-3';

  static const _ofSide = 'customer_id IN (SELECT id FROM customers WHERE side = ?)';
  static const _signed = 'CASE kind WHEN 1 THEN amount ELSE -amount END';
  static const _owing =
      '(balance > 0 OR EXISTS (SELECT 1 FROM balances b WHERE b.customer_id = customers.id AND b.balance > 0))';

  static const _createBalances = '''CREATE TABLE balances(
            customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
            currency TEXT NOT NULL,
            balance INTEGER NOT NULL,
            PRIMARY KEY (customer_id, currency)) WITHOUT ROWID''';

  /// Invoice lines of an entry, in the order they were written.
  static const _createItems = '''CREATE TABLE items(
            entry_id INTEGER NOT NULL REFERENCES entries(id) ON DELETE CASCADE,
            pos INTEGER NOT NULL,
            name TEXT NOT NULL,
            qty INTEGER NOT NULL,
            price INTEGER NOT NULL,
            PRIMARY KEY (entry_id, pos)) WITHOUT ROWID''';

  static const _sideIndex = 'CREATE INDEX customers_side_last ON customers(side, last_at DESC)';

  static Future<LedgerDb> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final file = path ?? p.join(await f.getDatabasesPath(), 'ledger.db');
    final db = await f.openDatabase(
      file,
      options: OpenDatabaseOptions(
        version: 4,
        singleInstance: file != inMemoryDatabasePath,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          final b = db.batch();
          b.execute('''CREATE TABLE customers(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            name_key TEXT NOT NULL DEFAULT '',
            phone TEXT NOT NULL DEFAULT '',
            note TEXT NOT NULL DEFAULT '',
            balance INTEGER NOT NULL DEFAULT 0,
            created INTEGER NOT NULL,
            last_at INTEGER NOT NULL,
            due INTEGER,
            reminded INTEGER,
            side INTEGER NOT NULL DEFAULT 0)''');
          b.execute('''CREATE TABLE entries(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
            kind INTEGER NOT NULL,
            amount INTEGER NOT NULL,
            note TEXT NOT NULL DEFAULT '',
            at INTEGER NOT NULL,
            created INTEGER NOT NULL,
            currency TEXT NOT NULL DEFAULT '')''');
          b.execute(_createBalances);
          b.execute(_createItems);
          b.execute('CREATE INDEX entries_customer_at ON entries(customer_id, at DESC, id DESC)');
          b.execute('CREATE INDEX entries_at ON entries(at)');
          b.execute('CREATE INDEX customers_last ON customers(last_at DESC)');
          b.execute('CREATE INDEX customers_balance ON customers(balance DESC)');
          b.execute('CREATE INDEX customers_name ON customers(name_key)');
          b.execute(_sideIndex);
          await b.commit(noResult: true);
        },
        onUpgrade: (db, from, _) async {
          // Version 2 adds other currencies; everything recorded before stays in the shop's own.
          if (from < 2) {
            await db.execute("ALTER TABLE entries ADD COLUMN currency TEXT NOT NULL DEFAULT ''");
            await db.execute(_createBalances);
          }
          // Version 3 adds invoice lines and the day of the last reminder.
          if (from < 3) {
            await db.execute(_createItems);
            await db.execute('ALTER TABLE customers ADD COLUMN reminded INTEGER');
          }
          // Version 4 adds suppliers; everyone recorded before is a customer.
          if (from < 4) {
            await db.execute('ALTER TABLE customers ADD COLUMN side INTEGER NOT NULL DEFAULT 0');
            await db.execute(_sideIndex);
          }
        },
      ),
    );
    return LedgerDb._(db);
  }

  Future<void> close() => db.close();

  // ---------- customers ----------

  Future<int> addCustomer({Side side = Side.customer, required String name, String phone = '', String note = '', int? now}) {
    final t = now ?? DateTime.now().millisecondsSinceEpoch;
    return db.insert('customers', {
      'side': side.index,
      'name': name.trim(),
      'name_key': searchKey(name),
      'phone': phone.trim(),
      'note': note.trim(),
      'created': t,
      'last_at': t,
    });
  }

  Future<void> updateCustomer(int id, {required String name, String phone = '', String note = ''}) => db.update(
        'customers',
        {'name': name.trim(), 'name_key': searchKey(name), 'phone': phone.trim(), 'note': note.trim()},
        where: 'id = ?',
        whereArgs: [id],
      );

  Future<void> setDue(int id, int? due) => db.update('customers', {'due': due}, where: 'id = ?', whereArgs: [id]);

  Future<void> markReminded(int id, [DateTime? at]) =>
      db.update('customers', {'reminded': (at ?? DateTime.now()).millisecondsSinceEpoch}, where: 'id = ?', whereArgs: [id]);

  /// Everyone with a payment day and something still to pay, customers and suppliers, the nearest day first.
  Future<List<Customer>> withDue({int limit = 300}) async =>
      _withOthers(await db.query('customers', where: 'due IS NOT NULL AND $_owing', orderBy: 'due ASC, id ASC', limit: limit));

  /// Customers with a phone number, for the owner's address book and messages to all.
  Future<List<Customer>> customersWithPhone() async {
    final rows = await db.query('customers', where: "side = 0 AND trim(phone) != ''", orderBy: 'name_key ASC, id ASC');
    return _withOthers(rows);
  }

  Future<void> deleteCustomer(int id) => db.delete('customers', where: 'id = ?', whereArgs: [id]);

  Future<Customer?> customer(int id) async {
    final r = await db.query('customers', where: 'id = ?', whereArgs: [id], limit: 1);
    return r.isEmpty ? null : (await _withOthers(r)).first;
  }

  /// Customers from their rows plus their balances in other currencies, in one extra query.
  Future<List<Customer>> _withOthers(List<Map<String, Object?>> rows) async {
    if (rows.isEmpty) return [];
    final ids = rows.map((r) => r['id'] as int).join(',');
    final bs = await db.rawQuery('SELECT customer_id, currency, balance FROM balances WHERE customer_id IN ($ids) ORDER BY customer_id, currency');
    final others = <int, Map<String, int>>{};
    for (final b in bs) {
      (others[b['customer_id'] as int] ??= {})[b['currency'] as String] = b['balance'] as int;
    }
    return [for (final r in rows) Customer.fromRow(r, others[r['id'] as int] ?? const {})];
  }

  /// Codes of the other currencies that have entries.
  Future<List<String>> usedCurrencies() async {
    final r = await db.rawQuery('SELECT DISTINCT currency FROM balances ORDER BY currency');
    return [for (final x in r) x['currency'] as String];
  }

  (String, List<Object?>) _where(Side side, CustomerFilter filter, String query, int todayStart) {
    final parts = <String>['side = ?'];
    final args = <Object?>[side.index];
    switch (filter) {
      case CustomerFilter.all:
        break;
      case CustomerFilter.owing:
        parts.add(_owing);
      case CustomerFilter.overdue:
        parts.add('$_owing AND due IS NOT NULL AND due < ?');
        args.add(todayStart);
      case CustomerFilter.settled:
        parts.add('NOT $_owing');
    }
    final q = searchKey(query);
    if (q.isNotEmpty) {
      final like = '%${q.replaceAll('%', '').replaceAll('_', '')}%';
      final digits = q.replaceAll(RegExp(r'\D'), '');
      if (digits.length >= 3) {
        parts.add("(name_key LIKE ? OR replace(replace(phone, ' ', ''), '-', '') LIKE ?)");
        args.addAll([like, '%$digits%']);
      } else {
        parts.add('name_key LIKE ?');
        args.add(like);
      }
    }
    return (parts.join(' AND '), args);
  }

  Future<List<Customer>> customers({
    Side side = Side.customer,
    CustomerFilter filter = CustomerFilter.all,
    CustomerSort sort = CustomerSort.recent,
    String query = '',
    int limit = pageSize,
    int offset = 0,
    DateTime? now,
  }) async {
    final today = dayStart(now ?? DateTime.now()).millisecondsSinceEpoch;
    final (where, args) = _where(side, filter, query, today);
    final order = switch (sort) {
      CustomerSort.recent => 'last_at DESC, id DESC',
      CustomerSort.highest =>
        'balance DESC, (SELECT COALESCE(MAX(b.balance), 0) FROM balances b WHERE b.customer_id = customers.id) DESC, last_at DESC',
      CustomerSort.name => 'name_key ASC, id ASC',
    };
    final rows = await db.query(
      'customers',
      where: where,
      whereArgs: args,
      orderBy: order,
      limit: limit,
      offset: offset,
    );
    return _withOthers(rows);
  }

  Future<int> countCustomers({Side side = Side.customer, CustomerFilter filter = CustomerFilter.all, String query = '', DateTime? now}) async {
    final today = dayStart(now ?? DateTime.now()).millisecondsSinceEpoch;
    final (where, args) = _where(side, filter, query, today);
    final r = await db.rawQuery('SELECT COUNT(*) AS n FROM customers WHERE $where', args);
    return (r.first['n'] as int?) ?? 0;
  }

  // ---------- entries ----------

  /// Records an entry and returns its id. A credit with [due] sets the promised payment date.
  Future<int> addEntry({
    required int customerId,
    required EntryKind kind,
    required int amount,
    String currency = '',
    String note = '',
    required int at,
    int? due,
    int? now,
    List<Item> items = const [],
  }) {
    if (amount <= 0) throw ArgumentError.value(amount, 'amount');
    return db.transaction((txn) async {
      final id = await txn.insert('entries', {
        'customer_id': customerId,
        'kind': Entry.kindValue(kind),
        'amount': amount,
        'currency': currency,
        'note': note.trim(),
        'at': at,
        'created': now ?? DateTime.now().millisecondsSinceEpoch,
      });
      await _writeItems(txn, id, items);
      if (kind == EntryKind.credit && due != null) {
        await txn.update('customers', {'due': due}, where: 'id = ?', whereArgs: [customerId]);
      }
      await _recompute(txn, customerId);
      return id;
    });
  }

  Future<void> updateEntry(Entry e) => db.transaction((txn) async {
        await txn.update('entries',
            {'kind': Entry.kindValue(e.kind), 'amount': e.amount, 'currency': e.currency, 'note': e.note.trim(), 'at': e.at},
            where: 'id = ?', whereArgs: [e.id]);
        await txn.delete('items', where: 'entry_id = ?', whereArgs: [e.id]);
        await _writeItems(txn, e.id, e.items);
        await _recompute(txn, e.customerId);
      });

  Future<void> _writeItems(Transaction txn, int entryId, List<Item> items) async {
    if (items.isEmpty) return;
    final b = txn.batch();
    for (final (i, item) in items.indexed) {
      b.insert('items', item.toRow(entryId, i));
    }
    await b.commit(noResult: true);
  }

  /// Entries from their rows plus their invoice lines, in one extra query.
  Future<List<Entry>> _withItems(DatabaseExecutor db, List<Map<String, Object?>> rows) async {
    if (rows.isEmpty) return [];
    final ids = rows.map((r) => r['id'] as int).join(',');
    final items = <int, List<Item>>{};
    for (final r in await db.rawQuery('SELECT * FROM items WHERE entry_id IN ($ids) ORDER BY entry_id, pos')) {
      (items[r['entry_id'] as int] ??= []).add(Item.fromRow(r));
    }
    return [for (final r in rows) Entry.fromRow(r, items[r['id'] as int] ?? const [])];
  }

  /// Things sold (or bought from suppliers) before, most often first, each with its latest price.
  Future<List<Item>> usualItems({Side side = Side.customer, int limit = 12}) async {
    final rows = await db.rawQuery('''SELECT name, COUNT(*) AS n, MAX(entry_id) AS last FROM items
        WHERE name != '' AND entry_id IN (SELECT id FROM entries WHERE $_ofSide)
        GROUP BY name ORDER BY n DESC, last DESC LIMIT ?''', [side.index, limit]);
    if (rows.isEmpty) return [];
    final prices = <String, int>{};
    for (final r in await db.rawQuery(
        'SELECT name, price FROM items WHERE entry_id IN (${rows.map((r) => r['last']).toSet().join(',')}) ORDER BY entry_id, pos')) {
      prices[r['name'] as String] = r['price'] as int;
    }
    return [for (final r in rows) Item(name: r['name'] as String, price: prices[r['name']] ?? 0)];
  }

  /// Deletes an entry and returns it, so the caller can offer undo with [restoreEntry].
  Future<Entry?> deleteEntry(int id) => db.transaction((txn) async {
        final r = await txn.query('entries', where: 'id = ?', whereArgs: [id], limit: 1);
        if (r.isEmpty) return null;
        final e = (await _withItems(txn, r)).first;
        await txn.delete('entries', where: 'id = ?', whereArgs: [id]);
        await _recompute(txn, e.customerId);
        return e;
      });

  Future<void> restoreEntry(Entry e) => db.transaction((txn) async {
        await txn.insert('entries', e.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.delete('items', where: 'entry_id = ?', whereArgs: [e.id]);
        await _writeItems(txn, e.id, e.items);
        await _recompute(txn, e.customerId);
      });

  Future<void> _recompute(Transaction txn, int customerId) async {
    final rows = await txn.rawQuery(
      'SELECT currency, SUM($_signed) AS b, MAX(at) AS last FROM entries WHERE customer_id = ? GROUP BY currency',
      [customerId],
    );
    var balance = 0;
    int? last;
    var owes = false;
    await txn.delete('balances', where: 'customer_id = ?', whereArgs: [customerId]);
    for (final r in rows) {
      final currency = r['currency'] as String;
      final v = r['b'] as int;
      final at = r['last'] as int;
      if (last == null || at > last) last = at;
      if (v > 0) owes = true;
      if (currency.isEmpty) {
        balance = v;
      } else {
        await txn.insert('balances', {'customer_id': customerId, 'currency': currency, 'balance': v});
      }
    }
    await txn.rawUpdate(
      'UPDATE customers SET balance = ?, last_at = COALESCE(?, created), due = CASE WHEN ? = 1 THEN due ELSE NULL END WHERE id = ?',
      [balance, last, owes ? 1 : 0, customerId],
    );
  }

  /// One page of a customer's entries, newest first, each with the balance right after it in its own currency.
  /// [balances] are the balances after the newest entry of this page: the customer's balances
  /// for the first page, then what [nextBalances] returned for the previous pages.
  Future<List<EntryLine>> entries(int customerId, {required Map<String, int> balances, int limit = pageSize, int offset = 0}) async {
    final rows = await db.query('entries',
        where: 'customer_id = ?', whereArgs: [customerId], orderBy: 'at DESC, id DESC', limit: limit, offset: offset);
    final running = {...balances};
    final out = <EntryLine>[];
    for (final e in await _withItems(db, rows)) {
      final after = running[e.currency] ?? 0;
      out.add(EntryLine(e, after));
      running[e.currency] = after - e.signed;
    }
    return out;
  }

  /// Balances just before the oldest line of [page], given the ones it started from.
  static Map<String, int> nextBalances(Map<String, int> balances, List<EntryLine> page) {
    final out = {...balances};
    for (final l in page) {
      out[l.entry.currency] = l.balanceAfter - l.entry.signed;
    }
    return out;
  }

  Future<List<Entry>> allEntries(int customerId, {int? limit}) async {
    final rows = await db.query('entries', where: 'customer_id = ?', whereArgs: [customerId], orderBy: 'at DESC, id DESC', limit: limit);
    return _withItems(db, rows.reversed.toList());
  }

  /// The customer's balance in the entry's currency right after [e].
  Future<int> balanceAfter(Entry e) async {
    final r = await db.rawQuery(
      'SELECT COALESCE(SUM($_signed), 0) AS b FROM entries WHERE customer_id = ? AND currency = ? AND (at < ? OR (at = ? AND id <= ?))',
      [e.customerId, e.currency, e.at, e.at, e.id],
    );
    return r.first['b'] as int;
  }

  Future<int> countEntries(int customerId) async {
    final r = await db.rawQuery('SELECT COUNT(*) AS n FROM entries WHERE customer_id = ?', [customerId]);
    return (r.first['n'] as int?) ?? 0;
  }

  /// Total credit and total payments of a customer, by currency code.
  Future<Map<String, (int, int)>> customerTotals(int customerId) async {
    final rows = await db.rawQuery(
      'SELECT currency, SUM(CASE kind WHEN 1 THEN amount ELSE 0 END) AS g, SUM(CASE kind WHEN 2 THEN amount ELSE 0 END) AS p FROM entries WHERE customer_id = ? GROUP BY currency ORDER BY currency',
      [customerId],
    );
    return {for (final r in rows) r['currency'] as String: (r['g'] as int, r['p'] as int)};
  }

  // ---------- totals ----------

  /// Totals of a month by currency code; currencies without entries that month are absent.
  Future<Map<String, MonthTotals>> monthTotals(DateTime month, {Side side = Side.customer}) async {
    final from = DateTime(month.year, month.month).millisecondsSinceEpoch;
    final to = DateTime(month.year, month.month + 1).millisecondsSinceEpoch;
    final rows = await db.rawQuery(
      'SELECT currency, SUM(CASE kind WHEN 1 THEN amount ELSE 0 END) AS g, SUM(CASE kind WHEN 2 THEN amount ELSE 0 END) AS c, COUNT(*) AS n FROM entries WHERE at >= ? AND at < ? AND $_ofSide GROUP BY currency ORDER BY currency',
      [from, to, side.index],
    );
    return {for (final r in rows) r['currency'] as String: MonthTotals(r['g'] as int, r['c'] as int, r['n'] as int)};
  }

  Future<LedgerSummary> summary({Side side = Side.customer, DateTime? now}) async {
    final t = now ?? DateTime.now();
    final today = dayStart(t).millisecondsSinceEpoch;
    final r = await db.rawQuery('''SELECT
        COALESCE(SUM(CASE WHEN balance > 0 THEN balance ELSE 0 END), 0) AS owed,
        COALESCE(SUM(CASE WHEN balance < 0 THEN -balance ELSE 0 END), 0) AS adv,
        COUNT(*) AS n,
        COALESCE(SUM(CASE WHEN $_owing THEN 1 ELSE 0 END), 0) AS owing,
        COALESCE(SUM(CASE WHEN due IS NOT NULL AND due < ? AND $_owing THEN 1 ELSE 0 END), 0) AS late
      FROM customers WHERE side = ?''', [today, side.index]);
    final bs = await db.rawQuery('''SELECT currency,
        SUM(CASE WHEN balance > 0 THEN balance ELSE 0 END) AS owed,
        SUM(CASE WHEN balance < 0 THEN -balance ELSE 0 END) AS adv
      FROM balances WHERE $_ofSide GROUP BY currency ORDER BY currency''', [side.index]);
    final m = await monthTotals(t, side: side);
    final own = m[''] ?? const MonthTotals();
    final x = r.first;
    return LedgerSummary(
      owed: (x['owed'] as int?) ?? 0,
      advance: (x['adv'] as int?) ?? 0,
      customers: (x['n'] as int?) ?? 0,
      owing: (x['owing'] as int?) ?? 0,
      overdue: (x['late'] as int?) ?? 0,
      monthGiven: own.given,
      monthCollected: own.collected,
      others: {
        for (final b in bs)
          b['currency'] as String: CurrencyTotals(
            owed: b['owed'] as int,
            advance: b['adv'] as int,
            monthCollected: m[b['currency']]?.collected ?? 0,
          ),
      },
    );
  }

  // ---------- backup ----------

  /// [country] and [currencies] are the shop's settings the amounts depend on; a restore puts them back.
  Future<Map<String, Object?>> exportData({DateTime? now, String? country, List<String> currencies = const []}) async {
    final cs = await db.query('customers', orderBy: 'id ASC');
    final es = await db.query('entries', orderBy: 'id ASC');
    final items = await db.query('items', orderBy: 'entry_id ASC, pos ASC');
    return {
      'format': cs.any((r) => r['side'] == 1)
          ? backupFormat3
          : es.any((r) => (r['currency'] as String).isNotEmpty)
              ? backupFormat2
              : backupFormat,
      'version': 3,
      'at': (now ?? DateTime.now()).toIso8601String(),
      'country': ?country,
      'currencies': currencies,
      'customers': [for (final r in cs) Customer.fromRow(r).toJson()],
      'entries': [for (final r in es) Entry.fromRow(r).toRow()],
      if (items.isNotEmpty) 'items': items,
    };
  }

  /// Checks a backup and returns (customers, entries), or null when it is not a usable backup.
  static (int, int)? inspect(Object? data) {
    if (data is! Map || !const {backupFormat, backupFormat2, backupFormat3}.contains(data['format'])) return null;
    final cs = data['customers'];
    final es = data['entries'];
    if (cs is! List || es is! List) return null;
    final ids = <int>{};
    for (final c in cs) {
      if (c is! Map || c['id'] is! int || c['name'] is! String || (c['name'] as String).trim().isEmpty) return null;
      if (c['created'] is! int || c['last_at'] is! int) return null;
      if (c['side'] != null && c['side'] != 0 && c['side'] != 1) return null;
      ids.add(c['id'] as int);
    }
    for (final e in es) {
      if (e is! Map || e['id'] is! int || e['customer_id'] is! int || !ids.contains(e['customer_id'])) return null;
      if (e['kind'] != 1 && e['kind'] != 2) return null;
      if (e['amount'] is! int || (e['amount'] as int) <= 0 || e['at'] is! int || e['created'] is! int) return null;
      if (e['currency'] != null && e['currency'] is! String) return null;
    }
    final items = data['items'];
    if (items != null) {
      if (items is! List) return null;
      final entryIds = {for (final e in es) (e as Map)['id']};
      for (final i in items) {
        if (i is! Map || !entryIds.contains(i['entry_id']) || i['pos'] is! int || i['name'] is! String) return null;
        if (i['qty'] is! int || i['price'] is! int) return null;
      }
    }
    return (cs.length, es.length);
  }

  /// Replaces everything with a backup checked by [inspect]. All or nothing.
  Future<void> importData(Map<String, Object?> data) async {
    if (inspect(data) == null) throw const FormatException('not a backup');
    await db.transaction((txn) async {
      await txn.delete('balances');
      await txn.delete('items');
      await txn.delete('entries');
      await txn.delete('customers');
      final b = txn.batch();
      for (final c in (data['customers'] as List).cast<Map>()) {
        final name = (c['name'] as String).trim();
        b.insert('customers', {
          'id': c['id'],
          'side': c['side'] == 1 ? 1 : 0,
          'name': name,
          'name_key': searchKey(name),
          'phone': (c['phone'] as String?) ?? '',
          'note': (c['note'] as String?) ?? '',
          'created': c['created'],
          'last_at': c['last_at'],
          'due': c['due'] is int ? c['due'] : null,
          'reminded': c['reminded'] is int ? c['reminded'] : null,
        });
      }
      for (final e in (data['entries'] as List).cast<Map>()) {
        b.insert('entries', {
          'id': e['id'],
          'customer_id': e['customer_id'],
          'kind': e['kind'],
          'amount': e['amount'],
          'currency': (e['currency'] as String?) ?? '',
          'note': (e['note'] as String?) ?? '',
          'at': e['at'],
          'created': e['created'],
        });
      }
      for (final i in ((data['items'] as List?) ?? const []).cast<Map>()) {
        b.insert('items', {'entry_id': i['entry_id'], 'pos': i['pos'], 'name': i['name'], 'qty': i['qty'], 'price': i['price']});
      }
      await b.commit(noResult: true);
      await txn.rawInsert('''INSERT INTO balances(customer_id, currency, balance)
          SELECT customer_id, currency, SUM($_signed) FROM entries WHERE currency != '' GROUP BY customer_id, currency''');
      await txn.rawUpdate('''UPDATE customers SET
          balance = COALESCE((SELECT SUM($_signed) FROM entries WHERE customer_id = customers.id AND currency = ''), 0),
          last_at = COALESCE((SELECT MAX(at) FROM entries WHERE customer_id = customers.id), created)''');
      await txn.rawUpdate('UPDATE customers SET due = NULL WHERE NOT $_owing');
    });
  }
}
