import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../state/ledger.dart';
import '../widgets/common.dart';
import '../widgets/currencies.dart';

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

  Future<void> save() async {
    final app = context.read<AppState>();
    final v = parseAmount(amount.text, decimals: app.decimalsOf(currency));
    if (v == null) {
      setState(() => error = context.tr('amount_bad'));
      return;
    }
    if (saving) return;
    setState(() => saving = true);
    final ledger = context.read<Ledger>();
    final nav = Navigator.of(context);
    final e = widget.entry;
    Entry saved;
    if (e != null) {
      saved = e.copyWith(kind: kind, amount: v, currency: currency, note: note.text.trim(), at: date.millisecondsSinceEpoch);
      await ledger.change((db) => db.updateEntry(saved));
    } else {
      final now = DateTime.now().millisecondsSinceEpoch;
      final id = await ledger.change((db) => db.addEntry(
            customerId: widget.customer.id,
            kind: kind,
            amount: v,
            currency: currency,
            note: note.text,
            at: date.millisecondsSinceEpoch,
            due: kind == EntryKind.credit ? dueValue : null,
            now: now,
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
      );
    }
    nav.pop(saved);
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
    final title = editing ? context.t('title_edit') : context.t(credit ? 'title_credit' : 'title_payment', {'name': c.name});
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
                ButtonSegment(value: EntryKind.credit, label: Text(context.t('credit_word')), icon: const Icon(Icons.north_east_rounded)),
                ButtonSegment(value: EntryKind.payment, label: Text(context.t('payment_word')), icon: const Icon(Icons.south_west_rounded)),
              ],
              selected: {kind},
              onSelectionChanged: (s) => setState(() => kind = s.first),
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            key: const Key('amount'),
            controller: amount,
            autofocus: !editing,
            keyboardType: TextInputType.numberWithOptions(decimal: app.decimalsOf(currency) > 0),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹.,٫٬]'))],
            textInputAction: TextInputAction.next,
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: color),
            onChanged: (_) {
              if (error != null) setState(() => error = null);
            },
            decoration: InputDecoration(
              labelText: context.t('amount'),
              suffixText: app.symbolOf(currency),
              errorText: error,
              prefixIcon: Icon(credit ? Icons.north_east_rounded : Icons.south_west_rounded, color: color),
            ),
          ),
          const SizedBox(height: 4),
          CurrencyChips(
            value: currency,
            also: c.others.keys,
            onChanged: (v) => setState(() {
              currency = v;
              error = null;
            }),
          ),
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
              hintText: context.t(credit ? 'note_hint_credit' : 'note_hint_payment'),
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
