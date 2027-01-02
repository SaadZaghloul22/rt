import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/countries.dart';
import '../data/ledger_db.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../state/ledger.dart';
import '../widgets/common.dart';

/// Backups are a JSON file the owner keeps wherever they like (Drive, WhatsApp to self, email).
class Backup {
  Backup._();

  static String fileName(DateTime t) =>
      'daftar-backup-${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}.json';

  static Future<void> export(BuildContext context) async {
    final app = context.read<AppState>();
    final ledger = context.read<Ledger>();
    try {
      final now = DateTime.now();
      final data = await ledger.db.exportData(now: now, country: app.country.code, currencies: app.extras);
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, fileName(now)));
      await file.writeAsString(jsonEncode(data), flush: true);
      final r = await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        title: tx(app.lang, 'backup_file_text'),
        subject: tx(app.lang, 'backup_file_text'),
      ));
      if (r.status != ShareResultStatus.dismissed) await app.markBackup(now);
    } catch (e) {
      debugPrint('backup: $e');
      toast(tx(app.lang, 'backup_failed'));
    }
  }

  static Future<void> restore(BuildContext context) async {
    final app = context.read<AppState>();
    final ledger = context.read<Ledger>();
    XFile? f;
    try {
      f = await openFile();
    } catch (e) {
      debugPrint('restore pick: $e');
      toast(tx(app.lang, 'open_failed'));
      return;
    }
    if (f == null) return;
    Object? data;
    try {
      data = jsonDecode(await f.readAsString());
    } catch (_) {
      data = null;
    }
    final info = LedgerDb.inspect(data);
    if (info == null) {
      toast(tx(app.lang, 'restore_bad'));
      return;
    }
    if (!context.mounted) return;
    final current = ledger.summary.customers + ledger.suppliers.customers;
    final ok = await confirm(
      context,
      title: tx(app.lang, 'restore'),
      body: tx(app.lang, 'restore_q', {'a': current, 'b': info.$1, 'c': info.$2}),
      yes: tx(app.lang, 'restore_go'),
      danger: current > 0,
    );
    if (!ok) return;
    await ledger.change((db) => db.importData((data as Map).cast<String, Object?>()));
    await applySettings(app, data as Map);
    toast(tx(app.lang, 'restore_done'));
  }

  /// The country and extra currencies the backup's amounts were recorded with (absent in older backups).
  static Future<void> applySettings(AppState app, Map data) async {
    final country = data['country'];
    if (country is String && hasCountry(country)) await app.setCountry(country);
    final currencies = data['currencies'];
    if (currencies is List) await app.addExtras(currencies.whereType<String>());
  }
}
