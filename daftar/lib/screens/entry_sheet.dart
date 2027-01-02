import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../services/alerts.dart';
import '../state/app_state.dart';
import '../state/ledger.dart';
import '../widgets/common.dart';
import '../widgets/currencies.dart';
import '../widgets/items_editor.dart';
import 'paper_screen.dart';

/// Adds a credit or a payment for [customer], or edits [entry]. Returns the saved entry.
/// A new entry starts in [currency], normally the one of the customer's latest entry.
Future<Entry?> showEntrySheet(BuildContext context, {required Customer customer, required EntryKind kind, Entry? entry, String currency = ''}) =>
    showModalBottomSheet<Entry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => EntrySheet(customer: customer, kind: kind, entry: entry, currency: currency),
    );

enum DueChoice { none, week, month, pick }

class EntrySheet extends StatefulWidget {
  final Customer customer;
  final EntryKind kind;
  final Entry? entry;
  final String currency;
  const EntrySheet({super.key, required this.customer, required this.kind, this.entry, this.currency = ''});

  @override
  State<EntrySheet> createState() => EntrySheetState();
}

class EntrySheetState extends State<EntrySheet> {
  late final TextEditingController amount;
  late final TextEditingController note;
  late EntryKind kind;
  late String currency;
  late DateTime date;
  DueChoice due = DueChoice.none;
  DateTime? dueDate;
  String? error;
  bool saving = false;

  /// Invoice lines; while there are any, the amount is their total.
  final List<ItemRow> rows = [];
  List<Item> usual = const [];
  bool itemErrors = false;

  int get _decimals => context.read<AppState>().decimalsOf(currency);

  bool get editing => widget.entry != null;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    kind = e?.kind ?? widget.kind;
    currency = e?.currency ?? _startCurrency();
    final decimals = context.read<AppState>().decimalsOf(currency);
    amount = TextEditingController(text: e == null ? '' : amountInput(e.amount, decimals: decimals));
    note = TextEditingController(text: e?.note ?? '');
    date = e?.date ?? DateTime.now();
    for (final i in e?.items ?? const <Item>[]) {
      rows.add(ItemRow.of(i, decimals));
    }
    if (kind == EntryKind.credit) _loadUsual();
  }

  Future<void> _loadUsual() async {
    final list = await context.read<Ledger>().db.usualItems(side: widget.customer.side);
    if (mounted && list.isNotEmpty) setState(() => usual = list);
  }

  void addItem([Item? i]) {
    setState(() {
      // A usual item fills the empty line the owner is looking at.
      if (i != null && rows.isNotEmpty && rows.last.blank) _drop(rows.removeLast());
      final row = i == null ? ItemRow() : ItemRow.of(i, _decimals);
      rows.add(row);
      if (i == null) WidgetsBinding.instance.addPostFrameCallback((_) => row.focus.requestFocus());
    });
    _sumItems();
  }

  void removeItem(ItemRow r) {
    setState(() => rows.remove(r));
    _drop(r);
    _sumItems();
  }

  /// Its text fields still use the controllers until the next frame.
  void _drop(ItemRow r) => WidgetsBinding.instance.addPostFrameCallback((_) => r.dispose());

  void _sumItems() {
    if (rows.isEmpty) return setState(() => itemErrors = false);
    final d = _decimals;
    final sum = Item.sum([for (final r in rows) ?r.item(d)], d);
    setState(() {
      amount.text = sum == 0 ? '' : amountInput(sum, decimals: d);
      error = null;
    });
  }

  /// A payment starts in the currency owed when there is only one.
  String _startCurrency() {
    final owed = [
      for (final (c, v) in widget.customer.open)
        if (v > 0) c,
    ];
    return widget.kind == EntryKind.payment && owed.length == 1 ? owed.single : widget.currency;
  }

  @override
  void dispose() {
    amount.dispose();
    note.dispose();
    for (final r in rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (d == null) return;
    // Keep the time of day, so entries made on the same day stay in order.
    final t = dayStart(d) == dayStart(now) ? now : DateTime(d.year, d.month, d.day, date.hour, date.minute);
    setState(() => date = t);
  }

  Future<void> pickDue() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: dueDate ?? now.add(const Duration(days: 14)),
      firstDate: dayStart(now),
      lastDate: DateTime(now.year + 3, 12, 31),
    );
    if (d == null) return;
    setState(() {
      due = DueChoice.pick;
      dueDate = dayStart(d);
    });
  }

  int? get dueValue {
    final today = dayStart(DateTime.now());
    return switch (due) {
      DueChoice.none => null,
      DueChoice.week => today.add(const Duration(days: 7)).millisecondsSinceEpoch,
      DueChoice.month => DateTime(today.year, today.month + 1, today.day).millisecondsSinceEpoch,
      DueChoice.pick => dueDate?.millisecondsSinceEpoch,
    };
  }

  Side get side => widget.customer.side;

  Future<void> save() async {
    final d = _decimals;
    final lines = kind == EntryKind.credit ? rows.where((r) => !r.blank).toList() : const <ItemRow>[];
    final items = [for (final r in lines) ?r.item(d)];
    if (items.length != lines.length) {
      setState(() {
        itemErrors = true;
        error = context.tr('items_bad');
      });
      return;
    }
    final v = items.isEmpty ? parseAmount(amount.text, decimals: d) : Item.sum(items, d);
    if (v == null || v <= 0) {
      setState(() => error = context.tr('amount_bad'));
      return;
    }
    if (saving) return;
    setState(() => saving = true);
    final ledger = context.read<Ledger>();
    final app = context.read<AppState>();
    final nav = Navigator.of(context);
    final e = widget.entry;
    Entry saved;
    if (e != null) {
      saved = e.copyWith(kind: kind, amount: v, currency: currency, note: note.text.trim(), at: date.millisecondsSinceEpoch, items: items);
      await ledger.change((db) => db.updateEntry(saved));
    } else {
      final now = DateTime.now().millisecondsSinceEpoch;
      final day = kind == EntryKind.credit ? dueValue : null;
      final id = await ledger.change((db) => db.addEntry(
            customerId: widget.customer.id,
            kind: kind,
            amount: v,
            currency: currency,
            note: note.text,
            at: date.millisecondsSinceEpoch,
            due: day,
            now: now,
            items: items,
          ));
      saved = Entry(
        id: id,
        customerId: widget.customer.id,
        kind: kind,
        amount: v,
        currency: currency,
        note: note.text.trim(),
        at: date.millisecondsSinceEpoch,
        created: now,
        items: items,
      );
    }
    nav.pop(saved);
    // The first payment day is when alerts start to make sense; the phone asks once.
    if (kind == EntryKind.credit && e == null && dueValue != null && app.alerts == null) unawaited(allowAlerts(app));
  }

  Future<void> delete() async {
    final e = widget.entry;
    if (e == null) return;
    final ledger = context.read<Ledger>();
    final lang = context.read<AppState>().lang;
    Navigator.of(context).pop();
    final removed = await ledger.change((db) => db.deleteEntry(e.id));
    if (removed == null) return;
    toast(
      tx(lang, 'entry_deleted'),
      action: SnackBarAction(label: tx(lang, 'undo'), onPressed: () => ledger.change((db) => db.restoreEntry(removed))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final credit = kind == EntryKind.credit;
    final color = credit ? AppColors.debt(context) : AppColors.pay(context);
    final c = widget.customer;
    final owed = c.balanceIn(currency);
    final listed = credit && rows.isNotEmpty;
    final title = editing ? context.t('title_edit') : context.ts(credit ? 'title_credit' : 'title_payment', side, {'name': c.name});
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          if (editing) ...[
            const SizedBox(height: 12),
            SegmentedButton<EntryKind>(
              segments: [
                ButtonSegment(value: EntryKind.credit, label: Text(context.ts('credit_word', side)), icon: const Icon(Icons.north_east_rounded)),
                ButtonSegment(value: EntryKind.payment, label: Text(context.t('payment_word')), icon: const Icon(Icons.south_west_rounded)),
              ],
              selected: {kind},
              onSelectionChanged: (s) {
                setState(() => kind = s.first);
                if (kind == EntryKind.credit && usual.isEmpty) _loadUsual();
              },
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            key: const Key('amount'),
            controller: amount,
            autofocus: !editing,
            readOnly: listed,
            keyboardType: TextInputType.numberWithOptions(decimal: app.decimalsOf(currency) > 0),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹.,٫٬]'))],
            textInputAction: TextInputAction.next,
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: color),
            onChanged: (_) {
              if (error != null) setState(() => error = null);
            },
            decoration: InputDecoration(
              labelText: context.t(listed ? 'items_sum' : 'amount'),
              suffixText: app.symbolOf(currency),
              errorText: error,
              prefixIcon: Icon(credit ? Icons.north_east_rounded : Icons.south_west_rounded, color: color),
            ),
          ),
          const SizedBox(height: 4),
          CurrencyChips(
            value: currency,
            also: c.others.keys,
            onChanged: (v) {
              setState(() {
                currency = v;
                error = null;
              });
              if (listed) _sumItems();
            },
          ),
          if (credit) ...[
            const SizedBox(height: 4),
            if (listed)
              ItemsEditor(
                rows: rows,
                usual: usual,
                decimals: app.decimalsOf(currency),
                symbol: app.symbolOf(currency),
                showErrors: itemErrors,
                onChanged: _sumItems,
                onAdd: addItem,
                onPick: addItem,
                onRemove: removeItem,
              )
            else
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: const Key('items-open'),
                  onPressed: addItem,
                  icon: const Icon(Icons.playlist_add_rounded),
                  label: Text(context.t('items_add')),
                ),
              ),
          ],
          if (!credit && !editing && owed > 0) ...[
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionChip(
                key: const Key('pay-all'),
                avatar: Icon(Icons.done_all_rounded, size: 18, color: AppColors.pay(context)),
                label: Text(context.t('pay_all', {'v': moneyOf(context, owed, currency)})),
                onPressed: () => setState(() {
                  amount.text = amountInput(owed, decimals: app.decimalsOf(currency));
                  error = null;
                }),
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            key: const Key('note'),
            controller: note,
            maxLength: 120,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => save(),
            decoration: InputDecoration(
              labelText: context.t('note'),
              hintText: context.ts(credit ? 'note_hint_credit' : 'note_hint_payment', side),
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          ListTile(
            key: const Key('date'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today_rounded),
            title: Text(context.t('date')),
            trailing: Text(dateText(date, app.lang), style: const TextStyle(fontWeight: FontWeight.w700)),
            onTap: pickDate,
          ),
          if (credit && !editing) ...[
            Text(context.t('due'), style: TextStyle(fontSize: 13.5, color: Theme.of(context).hintColor, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final (d, k) in [(DueChoice.none, 'due_none'), (DueChoice.week, 'due_week'), (DueChoice.month, 'due_month')])
                ChoiceChip(
                  key: Key('due-${d.name}'),
                  label: Text(context.t(k)),
                  selected: due == d,
                  onSelected: (_) => setState(() => due = d),
                ),
              ChoiceChip(
                key: const Key('due-pick'),
                label: Text(due == DueChoice.pick && dueDate != null ? dateText(dueDate!, app.lang) : context.t('due_pick')),
                avatar: const Icon(Icons.event_rounded, size: 18),
                selected: due == DueChoice.pick,
                onSelected: (_) => pickDue(),
              ),
            ]),
          ],
          const SizedBox(height: 20),
          Row(children: [
            if (editing) ...[
              IconButton.outlined(
                key: const Key('delete-entry'),
                tooltip: context.t('delete'),
                onPressed: delete,
                icon: Icon(Icons.delete_outline_rounded, color: AppColors.debt(context)),
              ),
              // The invoice of a purchase is the supplier's to write.
              if (!side.isSupplier || widget.entry!.kind == EntryKind.payment) ...[
                const SizedBox(width: 8),
                IconButton.outlined(
                  key: const Key('entry-invoice'),
                  tooltip: context.ts(widget.entry!.kind == EntryKind.credit ? 'doc_invoice' : 'doc_receipt', side),
                  onPressed: () => openInvoice(context, c, widget.entry!),
                  icon: const Icon(Icons.receipt_long_rounded),
                ),
              ],
              const SizedBox(width: 12),
            ],
            Expanded(
              child: FilledButton(
                key: const Key('save-entry'),
                style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white),
                onPressed: saving ? null : save,
                child: Text(context.t('save')),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
