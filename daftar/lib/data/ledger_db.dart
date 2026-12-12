import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/format.dart';
import 'models.dart';

/// The whole ledger lives in one SQLite file on the phone.
/// Each customer row carries its balance, so lists and totals never sum all entries;
/// the balance is recomputed from that customer's entries inside the same transaction as every change.
class LedgerDb {
  final Database db;
  LedgerDb._(this.db);

  static const pageSize = 40;
  static const backupFormat = 'daftar-backup';

  static Future<LedgerDb> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final file = path ?? p.join(await f.getDatabasesPath(), 'ledger.db');
    final db = await f.openDatabase(
      file,
      options: OpenDatabaseOptions(
        version: 1,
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
            due INTEGER)''');
          b.execute('''CREATE TABLE entries(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
            kind INTEGER NOT NULL,
            amount INTEGER NOT NULL,
            note TEXT NOT NULL DEFAULT '',
            at INTEGER NOT NULL,
            created INTEGER NOT NULL)''');
          b.execute('CREATE INDEX entries_customer_at ON entries(customer_id, at DESC, id DESC)');
          b.execute('CREATE INDEX entries_at ON entries(at)');
          b.execute('CREATE INDEX customers_last ON customers(last_at DESC)');
          b.execute('CREATE INDEX customers_balance ON customers(balance DESC)');
          b.execute('CREATE INDEX customers_name ON customers(name_key)');
          await b.commit(noResult: true);
        },
      ),
    );
    return LedgerDb._(db);
  }

  Future<void> close() => db.close();

  // ---------- customers ----------

  Future<int> addCustomer({required String name, String phone = '', String note = '', int? now}) {
    final t = now ?? DateTime.now().millisecondsSinceEpoch;
    return db.insert('customers', {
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

  Future<void> deleteCustomer(int id) => db.delete('customers', where: 'id = ?', whereArgs: [id]);

  Future<Customer?> customer(int id) async {
    final r = await db.query('customers', where: 'id = ?', whereArgs: [id], limit: 1);
    return r.isEmpty ? null : Customer.fromRow(r.first);
  }

  (String, List<Object?>) _where(CustomerFilter filter, String query, int todayStart) {
    final parts = <String>[];
    final args = <Object?>[];
    switch (filter) {
      case CustomerFilter.all:
        break;
      case CustomerFilter.owing:
        parts.add('balance > 0');
      case CustomerFilter.overdue:
        parts.add('balance > 0 AND due IS NOT NULL AND due < ?');
        args.add(todayStart);
      case CustomerFilter.settled:
        parts.add('balance <= 0');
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
    return (parts.isEmpty ? '' : parts.join(' AND '), args);
  }

  Future<List<Customer>> customers({
    CustomerFilter filter = CustomerFilter.all,
    CustomerSort sort = CustomerSort.recent,
    String query = '',
    int limit = pageSize,
    int offset = 0,
    DateTime? now,
  }) async {
    final today = dayStart(now ?? DateTime.now()).millisecondsSinceEpoch;
    final (where, args) = _where(filter, query, today);
    final order = switch (sort) {
      CustomerSort.recent => 'last_at DESC, id DESC',
      CustomerSort.highest => 'balance DESC, last_at DESC',
      CustomerSort.name => 'name_key ASC, id ASC',
    };
    final rows = await db.query(
      'customers',
      where: where.isEmpty ? null : where,
      whereArgs: args.isEmpty ? null : args,
      orderBy: order,
      limit: limit,
      offset: offset,
    );
    return rows.map(Customer.fromRow).toList();
  }

  Future<int> countCustomers({CustomerFilter filter = CustomerFilter.all, String query = '', DateTime? now}) async {
    final today = dayStart(now ?? DateTime.now()).millisecondsSinceEpoch;
    final (where, args) = _where(filter, query, today);
    final r = await db.rawQuery('SELECT COUNT(*) AS n FROM customers${where.isEmpty ? '' : ' WHERE $where'}', args);
    return (r.first['n'] as int?) ?? 0;
  }

  // ---------- entries ----------

  /// Records an entry and returns its id. A credit with [due] sets the promised payment date.
  Future<int> addEntry({
    required int customerId,
    required EntryKind kind,
    required int amount,
    String note = '',
    required int at,
    int? due,
    int? now,
  }) {
    if (amount <= 0) throw ArgumentError.value(amount, 'amount');
    return db.transaction((txn) async {
      final id = await txn.insert('entries', {
        'customer_id': customerId,
        'kind': Entry.kindValue(kind),
        'amount': amount,
        'note': note.trim(),
        'at': at,
        'created': now ?? DateTime.now().millisecondsSinceEpoch,
      });
      if (kind == EntryKind.credit && due != null) {
        await txn.update('customers', {'due': due}, where: 'id = ?', whereArgs: [customerId]);
      }
      await _recompute(txn, customerId);
      return id;
    });
  }

  Future<void> updateEntry(Entry e) => db.transaction((txn) async {
        await txn.update('entries', {'kind': Entry.kindValue(e.kind), 'amount': e.amount, 'note': e.note.trim(), 'at': e.at},
            where: 'id = ?', whereArgs: [e.id]);
        await _recompute(txn, e.customerId);
      });

  /// Deletes an entry and returns it, so the caller can offer undo with [restoreEntry].
  Future<Entry?> deleteEntry(int id) => db.transaction((txn) async {
        final r = await txn.query('entries', where: 'id = ?', whereArgs: [id], limit: 1);
        if (r.isEmpty) return null;
        final e = Entry.fromRow(r.first);
        await txn.delete('entries', where: 'id = ?', whereArgs: [id]);
        await _recompute(txn, e.customerId);
        return e;
      });

  Future<void> restoreEntry(Entry e) => db.transaction((txn) async {
        await txn.insert('entries', e.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
        await _recompute(txn, e.customerId);
      });

  Future<void> _recompute(Transaction txn, int customerId) async {
    final r = await txn.rawQuery(
      'SELECT COALESCE(SUM(CASE kind WHEN 1 THEN amount ELSE -amount END), 0) AS b, MAX(at) AS last FROM entries WHERE customer_id = ?',
      [customerId],
    );
    final balance = (r.first['b'] as int?) ?? 0;
    final last = r.first['last'] as int?;
    await txn.rawUpdate(
      'UPDATE customers SET balance = ?, last_at = COALESCE(?, created), due = CASE WHEN ? > 0 THEN due ELSE NULL END WHERE id = ?',
      [balance, last, balance, customerId],
    );
  }

  /// One page of a customer's entries, newest first, each with the balance right after it.
  /// [balanceBefore] is the balance after the newest entry of this page: the customer's balance
  /// for the first page, then the value [nextBalance] returned for the previous page.
  Future<List<EntryLine>> entries(int customerId, {required int balanceBefore, int limit = pageSize, int offset = 0}) async {
    final rows = await db.query('entries',
        where: 'customer_id = ?', whereArgs: [customerId], orderBy: 'at DESC, id DESC', limit: limit, offset: offset);
    var running = balanceBefore;
    final out = <EntryLine>[];
    for (final r in rows) {
      final e = Entry.fromRow(r);
      out.add(EntryLine(e, running));
      running -= e.signed;
    }
    return out;
  }

  static int nextBalance(List<EntryLine> page) => page.isEmpty ? 0 : page.last.balanceAfter - page.last.entry.signed;

  Future<List<Entry>> allEntries(int customerId, {int? limit}) async {
    final rows = await db.query('entries', where: 'customer_id = ?', whereArgs: [customerId], orderBy: 'at ASC, id ASC');
    final list = rows.map(Entry.fromRow).toList();
    if (limit != null && list.length > limit) return list.sublist(list.length - limit);
    return list;
  }

  Future<int> countEntries(int customerId) async {
    final r = await db.rawQuery('SELECT COUNT(*) AS n FROM entries WHERE customer_id = ?', [customerId]);
    return (r.first['n'] as int?) ?? 0;
  }

  Future<(int, int)> customerTotals(int customerId) async {
    final r = await db.rawQuery(
      'SELECT COALESCE(SUM(CASE kind WHEN 1 THEN amount ELSE 0 END), 0) AS g, COALESCE(SUM(CASE kind WHEN 2 THEN amount ELSE 0 END), 0) AS p FROM entries WHERE customer_id = ?',
      [customerId],
    );
    return ((r.first['g'] as int?) ?? 0, (r.first['p'] as int?) ?? 0);
  }

  // ---------- totals ----------

  Future<MonthTotals> monthTotals(DateTime month) async {
    final from = DateTime(month.year, month.month).millisecondsSinceEpoch;
    final to = DateTime(month.year, month.month + 1).millisecondsSinceEpoch;
    final r = await db.rawQuery(
      'SELECT COALESCE(SUM(CASE kind WHEN 1 THEN amount ELSE 0 END), 0) AS g, COALESCE(SUM(CASE kind WHEN 2 THEN amount ELSE 0 END), 0) AS c, COUNT(*) AS n FROM entries WHERE at >= ? AND at < ?',
      [from, to],
    );
    return MonthTotals((r.first['g'] as int?) ?? 0, (r.first['c'] as int?) ?? 0, (r.first['n'] as int?) ?? 0);
  }

  Future<LedgerSummary> summary({DateTime? now}) async {
    final t = now ?? DateTime.now();
    final today = dayStart(t).millisecondsSinceEpoch;
    final r = await db.rawQuery('''SELECT
        COALESCE(SUM(CASE WHEN balance > 0 THEN balance ELSE 0 END), 0) AS owed,
        COALESCE(SUM(CASE WHEN balance < 0 THEN -balance ELSE 0 END), 0) AS adv,
        COUNT(*) AS n,
        COALESCE(SUM(CASE WHEN balance > 0 THEN 1 ELSE 0 END), 0) AS owing,
        COALESCE(SUM(CASE WHEN balance > 0 AND due IS NOT NULL AND due < ? THEN 1 ELSE 0 END), 0) AS late
      FROM customers''', [today]);
    final m = await monthTotals(t);
    final x = r.first;
    return LedgerSummary(
      owed: (x['owed'] as int?) ?? 0,
      advance: (x['adv'] as int?) ?? 0,
      customers: (x['n'] as int?) ?? 0,
      owing: (x['owing'] as int?) ?? 0,
      overdue: (x['late'] as int?) ?? 0,
      monthGiven: m.given,
      monthCollected: m.collected,
    );
  }

  // ---------- backup ----------

  Future<Map<String, Object?>> exportData({DateTime? now}) async {
    final cs = await db.query('customers', orderBy: 'id ASC');
    final es = await db.query('entries', orderBy: 'id ASC');
    return {
      'format': backupFormat,
      'version': 1,
      'at': (now ?? DateTime.now()).toIso8601String(),
      'customers': [for (final r in cs) Customer.fromRow(r).toJson()],
      'entries': [for (final r in es) Entry.fromRow(r).toRow()],
    };
  }

  /// Checks a backup and returns (customers, entries), or null when it is not a usable backup.
  static (int, int)? inspect(Object? data) {
    if (data is! Map || data['format'] != backupFormat) return null;
    final cs = data['customers'];
    final es = data['entries'];
    if (cs is! List || es is! List) return null;
    final ids = <int>{};
    for (final c in cs) {
      if (c is! Map || c['id'] is! int || c['name'] is! String || (c['name'] as String).trim().isEmpty) return null;
      if (c['created'] is! int || c['last_at'] is! int) return null;
      ids.add(c['id'] as int);
    }
    for (final e in es) {
      if (e is! Map || e['id'] is! int || e['customer_id'] is! int || !ids.contains(e['customer_id'])) return null;
      if (e['kind'] != 1 && e['kind'] != 2) return null;
      if (e['amount'] is! int || (e['amount'] as int) <= 0 || e['at'] is! int || e['created'] is! int) return null;
    }
    return (cs.length, es.length);
  }

  /// Replaces everything with a backup checked by [inspect]. All or nothing.
  Future<void> importData(Map<String, Object?> data) async {
    if (inspect(data) == null) throw const FormatException('not a backup');
    await db.transaction((txn) async {
      await txn.delete('entries');
      await txn.delete('customers');
      final b = txn.batch();
      for (final c in (data['customers'] as List).cast<Map>()) {
        final name = (c['name'] as String).trim();
        b.insert('customers', {
          'id': c['id'],
          'name': name,
          'name_key': searchKey(name),
          'phone': (c['phone'] as String?) ?? '',
          'note': (c['note'] as String?) ?? '',
          'created': c['created'],
          'last_at': c['last_at'],
          'due': c['due'] is int ? c['due'] : null,
        });
      }
      for (final e in (data['entries'] as List).cast<Map>()) {
        b.insert('entries', {
          'id': e['id'],
          'customer_id': e['customer_id'],
          'kind': e['kind'],
          'amount': e['amount'],
          'note': (e['note'] as String?) ?? '',
          'at': e['at'],
          'created': e['created'],
        });
      }
      await b.commit(noResult: true);
      await txn.rawUpdate('''UPDATE customers SET
          balance = COALESCE((SELECT SUM(CASE kind WHEN 1 THEN amount ELSE -amount END) FROM entries WHERE customer_id = customers.id), 0),
          last_at = COALESCE((SELECT MAX(at) FROM entries WHERE customer_id = customers.id), created)''');
      await txn.rawUpdate('UPDATE customers SET due = NULL WHERE balance <= 0');
    });
  }
}
