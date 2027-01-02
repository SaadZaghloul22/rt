import '../core/format.dart';
import '../data/currencies.dart';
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

  /// [symbol] and [decimals] are the shop's own currency ('').
  String m(int milli, [String currency = '']) {
    if (currency.isEmpty) return money(milli, symbol: symbol, lang: lang, decimals: decimals);
    final c = currencyOf(currency);
    return money(milli, symbol: c.symbol(lang), lang: lang, decimals: c.decimals);
  }

  /// "500 ر.س و20 $": everything the customer owes, one amount per currency.
  String owedText(Customer c) {
    final owed = [
      for (final (currency, v) in c.open)
        if (v > 0) m(v, currency),
    ];
    return owed.isEmpty ? m(0) : owed.join(tx(lang, 'and_join'));
  }

  /// The wording for this account: suppliers read the same lines the other way round.
  String _t(Customer c, String key, [Map<String, Object?> args = const {}]) => tx(lang, sided(key, c.side.isSupplier), args);

  String _balanceLine(Customer c, int v, String currency) => _t(c, v >= 0 ? 'receipt_balance' : 'st_advance', {'v': m(v, currency)});

  String get shopName => shop.trim().isEmpty ? tx(lang, 'msg_shop_fallback') : shop.trim();

  /// The owner's own words with this customer's name, balance and the shop's name filled in.
  String personal(String text, Customer c) =>
      text.trim().replaceAll('{name}', c.name).replaceAll('{amount}', owedText(c)).replaceAll('{shop}', shopName);

  String reminder(Customer c) {
    final b = StringBuffer(personal(template.trim().isEmpty ? tx(lang, 'msg_default') : template, c));
    final due = c.dueDate;
    if (due != null && c.owes) b.write('\n${tx(lang, 'msg_due', {'d': dateText(due, lang)})}');
    return b.toString();
  }

  int decimalsOf(String currency) => currency.isEmpty ? decimals : currencyOf(currency).decimals;

  /// "• خبز × 3 = 6 ر.س"
  String itemLine(Item i, String currency) {
    final qty = i.qty == unit ? '' : ' × ${qtyText(i.qty)}';
    return '• ${i.name.trim().isEmpty ? tx(lang, 'item') : i.name.trim()}$qty = ${m(i.total(decimalsOf(currency)), currency)}';
  }

  /// Sent right after recording an entry; [c] already has the balances after it.
  String receipt(Customer c, Entry e) {
    final balance = c.balanceIn(e.currency);
    final lines = <String>[
      tx(lang, 'receipt_hello', {'name': c.name}),
      _t(c, e.kind == EntryKind.credit ? 'receipt_credit' : 'receipt_payment', {'amount': m(e.amount, e.currency), 'd': dateText(e.date, lang)}),
      for (final i in e.items) itemLine(i, e.currency),
      if (e.note.trim().isNotEmpty) '(${e.note.trim()})',
      if (c.settled) _t(c, 'receipt_clear') else _balanceLine(c, balance, e.currency),
      for (final (currency, v) in c.open)
        if (currency != e.currency) _balanceLine(c, v, currency),
      '— $shopName',
    ];
    return lines.join('\n');
  }

  /// A plain-text account statement, oldest entry first; long histories show the latest [max] entries.
  /// [totals] are (credit, paid) by currency code; each currency gets its own totals.
  String statement(Customer c, List<Entry> entries, {required Map<String, (int, int)> totals, required int total, DateTime? now, int max = 60}) {
    final b = StringBuffer()
      ..writeln(tx(lang, 'st_title', {'name': c.name}))
      ..writeln(tx(lang, 'st_from', {'shop': shopName}))
      ..writeln(tx(lang, 'st_date', {'d': dateText(now ?? DateTime.now(), lang)}));
    final shown = entries.length > max ? entries.sublist(entries.length - max) : entries;
    if (total > shown.length) b.writeln(tx(lang, 'st_last', {'n': shown.length}));
    b.writeln('━━━━━━━━━━');
    for (final e in shown) {
      final sign = e.kind == EntryKind.credit ? '+' : '−';
      final kind = _t(c, e.kind == EntryKind.credit ? 'credit_word' : 'payment_word');
      final note = e.note.trim().isEmpty ? '' : ' — ${e.note.trim()}';
      b.writeln('${shortDate(e.date, lang)} • $kind $sign${m(e.amount, e.currency)}$note');
    }
    for (final t in (totals.isEmpty ? const {'': (0, 0)} : totals).entries) {
      final (given, paid) = t.value;
      final balance = given - paid;
      b
        ..writeln('━━━━━━━━━━')
        ..writeln(_t(c, 'st_given', {'v': m(given, t.key)}))
        ..writeln(tx(lang, 'st_paid', {'v': m(paid, t.key)}))
        ..writeln(_t(c, balance >= 0 ? 'st_balance' : 'st_advance', {'v': m(balance, t.key)}));
    }
    return b.toString().trimRight();
  }
}

Uri? whatsappUri(String phone, String dial, String text) {
  final n = waNumber(phone, dial);
  if (n == null) return null;
  return Uri.parse('https://wa.me/$n?text=${Uri.encodeComponent(text)}');
}
