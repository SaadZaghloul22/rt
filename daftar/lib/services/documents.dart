import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../paper/paper.dart';
import 'messages.dart';

/// Invoices, payment receipts and statements as sheets of paper.
class Documents {
  final Messages msgs;

  /// Phone, address or anything else the owner wants under the shop's name.
  final String shopInfo;
  const Documents(this.msgs, {this.shopInfo = ''});

  String get _lang => msgs.lang;
  String _t(String k, [Map<String, Object?> a = const {}]) => tx(_lang, k, a);

  /// The wording for this account, which differs for suppliers.
  String _s(Customer c, String k) => _t(sided(k, c.side.isSupplier));

  /// The most entries a statement prints; older ones are carried in the opening balance.
  static const maxStatement = 400;

  PaperBuilder _paper(String title) => PaperBuilder(
        title: title,
        rtl: isRtl(_lang),
        pageLabel: (p, n) => _t('doc_page', {'p': p, 'n': n}),
      );

  List<(String, double, FontWeight, Color?)> _customerBlock(Customer c, String label) => [
        (label, 11.5, FontWeight.w600, const Color(0xFF6B7385)),
        (c.name, 17, FontWeight.w800, null),
        if (c.phone.trim().isNotEmpty) (ltrPhone(c.phone), 12.5, FontWeight.w400, null),
      ];

  void _footer(PaperBuilder p) {
    p
      ..gap(6)
      ..text(_t('doc_not_tax'), size: 9, color: p.muted, align: TextAlign.center, after: 0)
      ..text(_t('doc_made_with'), size: 9, color: p.muted, align: TextAlign.center, after: 0);
  }

  /// The invoice of a credit, or the receipt of a payment. [after] is the balance right after it.
  PaperDoc invoice(Customer c, Entry e, {required int after}) {
    final credit = e.kind == EntryKind.credit;
    final color = credit ? AppColors.ink : AppColors.paid;
    final d = msgs.decimalsOf(e.currency);
    final title = _s(c, credit ? 'doc_invoice' : 'doc_receipt');
    final p = _paper('$title ${e.id}')..banner(msgs.shopName, small: shopInfo.trim(), color: color);
    p.pair([
      ..._customerBlock(c, _s(c, credit ? 'doc_to' : 'doc_from')),
    ], [
      (title, 22, FontWeight.w800, color),
      (_t('doc_no', {'n': e.id}), 12.5, FontWeight.w600, null),
      (dateText(e.date, _lang), 12.5, FontWeight.w400, null),
    ]);
    p.gap(4);
    if (e.items.isNotEmpty) {
      p.table(
        color: color,
        size: 12.5,
        header: [
          PaperCell(_t('item'), flex: 5),
          PaperCell(_t('qty'), flex: 1.6, align: TextAlign.center),
          PaperCell(_t('price'), flex: 2.2, align: TextAlign.center),
          PaperCell(_t('line_total'), flex: 2.4, align: TextAlign.end),
        ],
        rows: [
          for (final i in e.items)
            [
              PaperCell(i.name.trim().isEmpty ? _t('item') : i.name.trim(), flex: 5),
              PaperCell(qtyText(i.qty), flex: 1.6, align: TextAlign.center),
              PaperCell(amountText(i.price, decimals: d), flex: 2.2, align: TextAlign.center),
              PaperCell(amountText(i.total(d), decimals: d), flex: 2.4, align: TextAlign.end, weight: FontWeight.w700),
            ],
        ],
      );
      if (e.note.trim().isNotEmpty) p.text(e.note.trim(), size: 12, color: p.muted, after: 8);
    } else {
      p.table(
        color: color,
        size: 12.5,
        header: [PaperCell(_t('doc_details'), flex: 5), PaperCell(_t('amount'), flex: 2.4, align: TextAlign.end)],
        rows: [
          [
            PaperCell(e.note.trim().isEmpty ? _t(credit ? 'doc_goods' : 'doc_paid') : e.note.trim(), flex: 5),
            PaperCell(msgs.m(e.amount, e.currency), flex: 2.4, align: TextAlign.end, weight: FontWeight.w700),
          ],
        ],
      );
    }
    final before = after - e.signed;
    p.totals([
      (_s(c, credit ? 'doc_total' : 'doc_received'), msgs.m(e.amount, e.currency), true),
      if (before != 0) (_s(c, before > 0 ? 'doc_before' : 'doc_before_credit'), msgs.m(before, e.currency), false),
      if (after == 0) (_s(c, 'doc_after'), _t('settled'), false) else (_s(c, after > 0 ? 'doc_after' : 'doc_after_credit'), msgs.m(after, e.currency), false),
    ], color: color);
    final due = c.dueDate;
    if (credit && due != null && after > 0) p.text(_t('msg_due', {'d': dateText(due, _lang)}), size: 13, weight: FontWeight.w700);
    _footer(p);
    return p.build();
  }

  /// [entries] oldest first, at most [maxStatement] of the customer's [total]; one table per currency.
  PaperDoc statement(Customer c, List<Entry> entries, {required Map<String, (int, int)> totals, required int total, DateTime? now}) {
    const color = AppColors.ink;
    final p = _paper(_t('st_title', {'name': c.name}))..banner(msgs.shopName, small: shopInfo.trim(), color: color);
    p.pair(_customerBlock(c, _s(c, 'doc_customer')), [
      (_t('statement'), 22, FontWeight.w800, color),
      (dateText(now ?? DateTime.now(), _lang), 12.5, FontWeight.w400, null),
      if (total > entries.length) (_t('st_last', {'n': entries.length}), 10, FontWeight.w400, p.muted),
    ]);
    final byCurrency = <String, List<Entry>>{for (final k in totals.keys) k: []};
    for (final e in entries) {
      (byCurrency[e.currency] ??= []).add(e);
    }
    if (byCurrency.isEmpty) p.text(_t('no_entries'), color: p.muted);
    for (final MapEntry(key: currency, value: list) in byCurrency.entries) {
      final (given, paid) = totals[currency] ?? (0, 0);
      final d = msgs.decimalsOf(currency);
      final balance = given - paid;
      var running = balance - list.fold<int>(0, (t, e) => t + e.signed);
      String signed(int v) => v < 0 ? '${amountText(v, decimals: d)}−' : amountText(v, decimals: d);
      p.gap(4);
      p.table(
        color: color,
        size: 11,
        header: [
          PaperCell(_t('date'), flex: 2.1),
          PaperCell(_t('doc_details'), flex: 4.4),
          PaperCell(_s(c, 'credit_word'), flex: 1.8, align: TextAlign.end),
          PaperCell(_t('payment_word'), flex: 1.8, align: TextAlign.end),
          PaperCell(_t('doc_balance'), flex: 2, align: TextAlign.end),
        ],
        rows: [
          if (running != 0)
            [
              const PaperCell('', flex: 2.1),
              PaperCell(_t('opening_note'), flex: 4.4, weight: FontWeight.w600),
              const PaperCell('', flex: 1.8),
              const PaperCell('', flex: 1.8),
              PaperCell(signed(running), flex: 2, align: TextAlign.end, weight: FontWeight.w700),
            ],
          for (final e in list)
            () {
              running += e.signed;
              final credit = e.kind == EntryKind.credit;
              return [
                PaperCell(dateText(e.date, _lang), flex: 2.1),
                PaperCell(_details(c, e), flex: 4.4),
                PaperCell(credit ? amountText(e.amount, decimals: d) : '', flex: 1.8, align: TextAlign.end, color: AppColors.owed),
                PaperCell(credit ? '' : amountText(e.amount, decimals: d), flex: 1.8, align: TextAlign.end, color: AppColors.paid),
                PaperCell(signed(running), flex: 2, align: TextAlign.end, weight: FontWeight.w700),
              ];
            }(),
        ],
      );
      p.need(96);
      p.totals([
        (_s(c, 'doc_given'), msgs.m(given, currency), false),
        (_t('doc_paid_total'), msgs.m(paid, currency), false),
        if (balance == 0)
          (_t('doc_balance'), _t('settled'), true)
        else
          (_s(c, balance > 0 ? 'doc_due_now' : 'doc_after_credit'), msgs.m(balance, currency), true),
      ], color: balance > 0 ? AppColors.owed : AppColors.paid);
    }
    final due = c.dueDate;
    if (due != null && c.owes) p.text(_t('msg_due', {'d': dateText(due, _lang)}), size: 13, weight: FontWeight.w700);
    p.need(40);
    _footer(p);
    return p.build();
  }

  /// The note, or the names of the items, or plainly what the entry is.
  String _details(Customer c, Entry e) {
    final names = e.items.map((i) => i.name.trim()).where((n) => n.isNotEmpty).join(_t('list_join'));
    final note = e.note.trim();
    if (names.isEmpty && note.isEmpty) return _s(c, e.kind == EntryKind.credit ? 'credit_word' : 'payment_word');
    if (names.isEmpty) return note;
    return note.isEmpty ? names : '$names — $note';
  }
}

/// A file name every phone accepts.
String docFileName(String s) {
  final clean = s.replaceAll(RegExp(r'[\\/:*?"<>|\n\r\t.]'), ' ').trim().replaceAll(RegExp(r'\s+'), '-');
  return clean.isEmpty ? 'daftar' : clean;
}
