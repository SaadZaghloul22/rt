import 'package:flutter/foundation.dart';

import '../data/ledger_db.dart';
import '../data/models.dart';

/// The open ledger plus a change counter: lists reload when [revision] moves.
class Ledger extends ChangeNotifier {
  final LedgerDb db;
  Ledger(this.db);

  int revision = 0;
  LedgerSummary summary = const LedgerSummary();

  Future<void> refresh() async {
    summary = await db.summary();
    revision++;
    notifyListeners();
  }

  /// Runs a change, then refreshes totals and lists.
  Future<T> change<T>(Future<T> Function(LedgerDb db) f) async {
    final r = await f(db);
    await refresh();
    return r;
  }
}
