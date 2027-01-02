// Runs inside the emulator: the real database, documents and contacts hand-over, reported through the log.
import 'dart:io';

import 'package:daftar/core/format.dart';
import 'package:daftar/data/ledger_db.dart';
import 'package:daftar/data/models.dart';
import 'package:daftar/main.dart';
import 'package:daftar/services/alerts.dart';
import 'package:daftar/services/documents.dart';
import 'package:daftar/services/messages.dart';
import 'package:daftar/services/phone.dart';
import 'package:daftar/state/app_state.dart';
import 'package:daftar/state/ledger.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ignore_for_file: avoid_print
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  final prefs = await SharedPreferences.getInstance();
  final app = AppState(prefs, defaultLang: 'ar', defaultCountry: 'SA');
  await app.setLang('ar');
  await app.setShop('بقالة الخير');
  final db = await LedgerDb.open();
  final ledger = Ledger(db);
  await ledger.refresh();
  runApp(DaftarRoot(app: app, ledger: ledger, checkUpdates: false));
  try {
    final now = DateTime.now();
    final id = await db.addCustomer(name: 'أبو فهد', phone: '0551234567');
    await db.addCustomer(name: 'مطعم الريان', phone: '0503344556');
    final entry = await db.addEntry(
      customerId: id,
      kind: EntryKind.credit,
      amount: 100 * unit,
      at: now.millisecondsSinceEpoch,
      items: const [Item(name: 'أرز', qty: 2000, price: 45500), Item(name: 'ماء', price: 9000)],
    );
    await ledger.refresh();
    final c = (await db.customer(id))!;
    final docs = Documents(Messages(lang: 'ar', shop: app.shop, symbol: app.symbol, decimals: app.decimals));
    final doc = docs.invoice(c, (await db.allEntries(id)).firstWhere((e) => e.id == entry), after: c.balance);
    final dir = (await getExternalStorageDirectory())!;
    final t = Stopwatch()..start();
    final pdf = await doc.pdf();
    print('CHECK pdf bytes=${pdf.length} ms=${t.elapsedMilliseconds}');
    File('${dir.path}/invoice.pdf').writeAsBytesSync(pdf, flush: true);
    File('${dir.path}/invoice.png').writeAsBytesSync(await doc.png(0), flush: true);
    final long = docs.statement(
      c,
      [for (var i = 0; i < 400; i++) Entry(id: i, customerId: id, kind: i.isEven ? EntryKind.credit : EntryKind.payment, amount: 25 * unit, note: 'مقاضي', at: now.millisecondsSinceEpoch - i * 1000, created: 0)],
      totals: const {'': (5000 * unit, 5000 * unit)},
      total: 400,
    );
    t.reset();
    final big = await long.pdf();
    print('CHECK long pages=${long.pageCount} bytes=${big.length} ms=${t.elapsedMilliseconds}');
    final supplier = await db.addCustomer(side: Side.supplier, name: 'مؤسسة النور');
    await db.addEntry(customerId: supplier, kind: EntryKind.credit, amount: 750 * unit, at: now.millisecondsSinceEpoch, due: DateTime(now.year, now.month, now.day + 5).millisecondsSinceEpoch);
    await ledger.refresh();
    print('CHECK allowed=${await allowAlerts(app)}');
    final keeper = AlertsKeeper(app, ledger);
    await Future<void>.delayed(const Duration(seconds: 3));
    final plan = planAlerts(await db.withDue(), docs.msgs, now: DateTime.now(), minutes: app.alertAt);
    print('CHECK alerts plan=${plan.length}');
    // one that comes now, to see it in the phone's own list
    final soon = DateTime.now().add(const Duration(minutes: 2));
    await alertsPhone.schedule([(at: DateTime(soon.year, soon.month, soon.day, soon.hour, soon.minute), title: plan.first.title, body: plan.first.body), ...plan], 'مواعيد السداد');
    keeper.dispose();
    print('CHECK whatsapps ${await Phone.whatsapps()}');
    final path = await Phone.writeContacts(await db.customersWithPhone(), (c) => '+${waNumber(c.phone, '966')}');
    await Future<void>.delayed(const Duration(seconds: 2));
    print('CHECK contacts opened=${await Phone.openContacts(path)}');
  } catch (e, s) {
    print('CHECK error $e $s');
  }
  print('CHECK end');
}
