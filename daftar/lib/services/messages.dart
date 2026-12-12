import '../core/format.dart';
import '../data/models.dart';
import '../l10n/strings.dart';

/// Texts sent to customers. Pure functions so they are easy to test.
class Messages {
  final String lang;
  final String shop;
  final String symbol;
  final int decimals;
  final String template;
  const Messages({required this.lang, required this.shop, required this.symbol, required this.decimals, this.template = ''});

  String m(int milli) => money(milli, symbol: symbol, lang: lang, decimals: decimals);

  String get shopName => shop.trim().isEmpty ? tx(lang, 'msg_shop_fallback') : shop.trim();

  String reminder(Customer c) {
    final base = template.trim().isEmpty ? tx(lang, 'msg_default') : template.trim();
    final b = StringBuffer(base.replaceAll('{name}', c.name).replaceAll('{amount}', m(c.balance)).replaceAll('{shop}', shopName));
    final due = c.dueDate;
    if (due != null && c.owes) b.write('\n${tx(lang, 'msg_due', {'d': dateText(due, lang)})}');
    return b.toString();
  }

  /// Sent right after recording an entry; [balance] is the customer's balance after it.
  String receipt(Customer c, Entry e, int balance) {
    final lines = <String>[
      tx(lang, 'receipt_hello', {'name': c.name}),
      tx(lang, e.kind == EntryKind.credit ? 'receipt_credit' : 'receipt_payment', {'amount': m(e.amount), 'd': dateText(e.date, lang)}),
      if (e.note.trim().isNotEmpty) '(${e.note.trim()})',
      balance == 0 ? tx(lang, 'receipt_clear') : (balance > 0 ? tx(lang, 'receipt_balance', {'v': m(balance)}) : tx(lang, 'st_advance', {'v': m(balance)})),
      '— $shopName',
    ];
    return lines.join('\n');
  }

  /// A plain-text account statement, oldest entry first; long histories show the latest [max] entries.
  String statement(Customer c, List<Entry> entries, {required int given, required int paid, required int total, DateTime? now, int max = 60}) {
    final b = StringBuffer()
      ..writeln(tx(lang, 'st_title', {'name': c.name}))
      ..writeln(tx(lang, 'st_from', {'shop': shopName}))
      ..writeln(tx(lang, 'st_date', {'d': dateText(now ?? DateTime.now(), lang)}));
    final shown = entries.length > max ? entries.sublist(entries.length - max) : entries;
    if (total > shown.length) b.writeln(tx(lang, 'st_last', {'n': shown.length}));
    b.writeln('━━━━━━━━━━');
    for (final e in shown) {
      final sign = e.kind == EntryKind.credit ? '+' : '−';
      final kind = tx(lang, e.kind == EntryKind.credit ? 'credit_word' : 'payment_word');
      final note = e.note.trim().isEmpty ? '' : ' — ${e.note.trim()}';
      b.writeln('${shortDate(e.date, lang)} • $kind $sign${m(e.amount)}$note');
    }
    b
      ..writeln('━━━━━━━━━━')
      ..writeln(tx(lang, 'st_given', {'v': m(given)}))
      ..writeln(tx(lang, 'st_paid', {'v': m(paid)}))
      ..write(c.balance >= 0 ? tx(lang, 'st_balance', {'v': m(c.balance)}) : tx(lang, 'st_advance', {'v': m(c.balance)}));
    return b.toString();
  }
}

Uri? whatsappUri(String phone, String dial, String text) {
  final n = waNumber(phone, dial);
  if (n == null) return null;
  return Uri.parse('https://wa.me/$n?text=${Uri.encodeComponent(text)}');
}
