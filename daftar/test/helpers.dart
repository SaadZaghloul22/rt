import 'package:daftar/data/ledger_db.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

bool _ready = false;

/// A fresh in-memory ledger; runs in this isolate so widget tests can drive it.
Future<LedgerDb> memoryDb() {
  if (!_ready) {
    sqfliteFfiInit();
    _ready = true;
  }
  return LedgerDb.open(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
}
