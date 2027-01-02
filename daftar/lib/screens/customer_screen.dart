import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/ledger_db.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../services/alerts.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../state/ledger.dart';
import '../widgets/common.dart';
import 'customer_form.dart';
import 'entry_sheet.dart';
import 'paper_screen.dart';

class CustomerScreen extends StatefulWidget {
  final int id;
  const CustomerScreen({super.key, required this.id});

  @override
  State<CustomerScreen> createState() => CustomerScreenState();
}

class CustomerScreenState extends State<CustomerScreen> {
  final _scroll = ScrollController();
  Customer? customer;
  List<EntryLine> _lines = [];
  bool _more = true;
  bool _loading = false;
  int _seen = -1;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) _loadMore();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rev = Provider.of<Ledger>(context).revision;
    if (rev != _seen) {
      _seen = rev;
      _reload();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final token = ++_token;
    final db = context.read<Ledger>().db;
    final c = await db.customer(widget.id);
    if (c == null) {
      if (mounted && token == _token) setState(() => customer = null);
      return;
    }
    final want = _lines.length < LedgerDb.pageSize ? LedgerDb.pageSize : _lines.length;
    final lines = await db.entries(c.id, balances: c.balances, limit: want);
    if (!mounted || token != _token) return;
    setState(() {
      customer = c;
      _lines = lines;
      _more = lines.length >= want;
    });
  }

  Future<void> _loadMore() async {
    final c = customer;
    if (_loading || !_more || c == null) return;
    _loading = true;
    final token = _token;
    final rows = await context.read<Ledger>().db.entries(c.id, balances: LedgerDb.nextBalances(c.balances, _lines), offset: _lines.length);
    _loading = false;
    if (!mounted || token != _token) return;
    setState(() {
      _lines = [..._lines, ...rows];
      _more = rows.length >= LedgerDb.pageSize;
    });
  }

  Future<void> addEntry(EntryKind kind) async {
    final c = customer;
    if (c == null) return;
    final r = await showEntrySheet(context, customer: c, kind: kind, currency: _lines.isEmpty ? '' : _lines.first.entry.currency);
    if (r == null || !mounted) return;
    final fresh = await context.read<Ledger>().db.customer(c.id);
    if (fresh == null || !mounted) return;
    final app = context.read<AppState>();
    final msg = messagesOf(context).receipt(fresh, r);
    toast(
      context.tr('entry_saved', {'v': moneyOf(context, fresh.balanceIn(r.currency), r.currency)}),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: context.trs('send_customer', fresh.side),
        // The choice needs this page; from anywhere else the message goes straight to WhatsApp.
        onPressed: () => mounted && !(fresh.side.isSupplier && r.kind == EntryKind.credit)
            ? chooseHowToSend(
                context,
                text: () => sendToCustomer(app, fresh.phone, msg),
                document: () => openInvoice(context, fresh, r),
              )
            : sendToCustomer(app, fresh.phone, msg),
      ),
    );
    StorePrompts.success();
  }

  Future<void> editEntry(Entry e) async {
    final c = customer;
    if (c == null) return;
    await showEntrySheet(context, customer: c, kind: e.kind, entry: e);
  }

  Future<void> remind() async {
    final c = customer;
    if (c == null) return;
    if (!c.owes) {
      toast(context.tr('nothing_owed'));
      return;
    }
    final db = context.read<Ledger>().db;
    await sendToCustomer(context.read<AppState>(), c.phone, messagesOf(context).reminder(c));
    await db.markReminded(c.id);
    StorePrompts.success();
  }

  Future<void> statement() async {
    final c = customer;
    if (c == null) return;
    await chooseHowToSend(context, text: _statementText, document: () => openStatement(context, c));
  }

  Future<void> _statementText() async {
    final c = customer;
    if (c == null) return;
    final db = context.read<Ledger>().db;
    final app = context.read<AppState>();
    final msgs = messagesOf(context);
    final totals = await db.customerTotals(c.id);
    final entries = await db.allEntries(c.id, limit: 60);
    final total = await db.countEntries(c.id);
    final text = msgs.statement(c, entries, totals: totals, total: total);
    if (c.phone.trim().isEmpty) {
      await SharePlus.instance.share(ShareParams(text: text));
    } else {
      await sendToCustomer(app, c.phone, text);
    }
  }

  Future<void> setDue() async {
    final c = customer;
    if (c == null) return;
    final app = context.read<AppState>();
    final ledger = context.read<Ledger>();
    final picked = await showModalBottomSheet<DueChoice>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (s) => SafeArea(
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(s.tr('due_title', {'name': c.name}), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          ),
          for (final (v, icon, k) in [
            (DueChoice.week, Icons.date_range_rounded, 'due_week'),
            (DueChoice.month, Icons.calendar_month_rounded, 'due_month'),
            (DueChoice.pick, Icons.event_rounded, 'due_pick'),
            if (c.due != null) (DueChoice.none, Icons.event_busy_rounded, 'due_remove'),
          ])
            ListTile(key: Key('set-due-${v.name}'), leading: Icon(icon), title: Text(s.tr(k)), onTap: () => Navigator.pop(s, v)),
          const SizedBox(height: 8),
        ])),
      ),
    );
    if (picked == null || !mounted) return;
    final today = dayStart(DateTime.now());
    DateTime? day;
    switch (picked) {
      case DueChoice.none:
        break;
      case DueChoice.week:
        day = DateTime(today.year, today.month, today.day + 7);
      case DueChoice.month:
        day = DateTime(today.year, today.month + 1, today.day);
      case DueChoice.pick:
        final now = c.dueDate;
        final d = await showDatePicker(
          context: context,
          initialDate: now != null && now.isAfter(today) ? now : DateTime(today.year, today.month, today.day + 14),
          firstDate: today,
          lastDate: DateTime(today.year + 3, 12, 31),
        );
        if (d == null) return;
        day = dayStart(d);
    }
    await ledger.change((db) => db.setDue(c.id, day?.millisecondsSinceEpoch));
    final note = day == null ? null : await dueNotice(app, day.millisecondsSinceEpoch);
    toast(note ?? tx(app.lang, 'saved'));
  }

  Future<void> editCustomer() async {
    final c = customer;
    if (c == null) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerForm(customer: c)));
  }

  Future<void> deleteCustomer() async {
    final c = customer;
    if (c == null) return;
    final ok = await confirm(
      context,
      title: context.trs('delete_customer', c.side),
      body: context.tr('delete_customer_q', {'name': c.name}),
      yes: context.tr('delete'),
      danger: true,
    );
    if (!ok || !mounted) return;
    final ledger = context.read<Ledger>();
    final msg = context.trs('deleted_customer', c.side);
    Navigator.of(context).pop();
    await ledger.change((db) => db.deleteCustomer(c.id));
    toast(msg);
  }

  @override
  Widget build(BuildContext context) {
    final c = customer;
    if (c == null) return Scaffold(appBar: AppBar());
    return Scaffold(
      appBar: AppBar(
        title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(key: const Key('edit-customer'), tooltip: context.t('edit'), icon: const Icon(Icons.edit_outlined), onPressed: editCustomer),
          PopupMenuButton<int>(
            key: const Key('customer-menu'),
            onSelected: (v) => v == 1 ? deleteCustomer() : null,
            itemBuilder: (c) => [
              PopupMenuItem(
                value: 1,
                child: Row(children: [
                  Icon(Icons.delete_outline_rounded, color: AppColors.debt(c)),
                  const SizedBox(width: 12),
                  Text(c.trs('delete_customer', customer!.side)),
                ]),
              ),
            ],
          ),
        ],
      ),
      body: CustomScrollView(
        key: const Key('entries-list'),
        controller: _scroll,
        slivers: [
          SliverToBoxAdapter(child: _Header(customer: c, onRemind: remind, onStatement: statement, onDue: setDue)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('gave'),
                    style: FilledButton.styleFrom(backgroundColor: AppColors.debt(context), foregroundColor: Colors.white),
                    onPressed: () => addEntry(EntryKind.credit),
                    icon: const Icon(Icons.north_east_rounded),
                    label: FittedBox(child: Text(context.ts('gave', c.side))),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('got'),
                    style: FilledButton.styleFrom(backgroundColor: AppColors.pay(context), foregroundColor: Colors.white),
                    onPressed: () => addEntry(EntryKind.payment),
                    icon: const Icon(Icons.south_west_rounded),
                    label: FittedBox(child: Text(context.ts('got', c.side))),
                  ),
                ),
              ]),
            ),
          ),
          if (_lines.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 40, 32, 40),
                child: Text(context.ts('no_entries', c.side), textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).hintColor, height: 1.6)),
              ),
            )
          else
            SliverList.builder(
              itemCount: _lines.length,
              itemBuilder: (_, i) {
                final line = _lines[i];
                final newDay = i == 0 || dayStart(_lines[i - 1].entry.date) != dayStart(line.entry.date);
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (newDay) _DayHeader(line.entry.date),
                  EntryTile(line: line, side: c.side, onTap: () => editEntry(line.entry)),
                ]);
              },
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final Customer customer;
  final VoidCallback onRemind;
  final VoidCallback onStatement;
  final VoidCallback onDue;
  const _Header({required this.customer, required this.onRemind, required this.onStatement, required this.onDue});

  @override
  Widget build(BuildContext context) {
    final c = customer;
    final lang = context.watch<AppState>().lang;
    final isLate = c.overdue(DateTime.now());
    final open = c.open;
    // One balance reads as before; several stack under the label, each in its own currency and colour.
    final mixed = c.owes && open.any((b) => b.$2 < 0);
    final due = c.dueDate;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Avatar(c.name, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (!mixed)
                    Text(standing(context, c),
                        style: TextStyle(fontSize: 13.5, color: Theme.of(context).hintColor, fontWeight: FontWeight.w600)),
                  for (final (currency, v) in open.isEmpty ? const [('', 0)] : open)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Money(v,
                            key: Key(currency.isEmpty ? 'customer-balance' : 'customer-balance-$currency'),
                            currency: currency,
                            size: open.length > 1 ? 24 : 30,
                            weight: FontWeight.w800),
                        if (mixed) ...[
                          const SizedBox(width: 8),
                          Text(context.ts(v > 0 ? 'owes' : 'advance', c.side), style: TextStyle(fontSize: 13, color: Theme.of(context).hintColor)),
                        ],
                      ]),
                    ),
                ]),
              ),
            ]),
            if (due != null && c.owes) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (isLate ? AppColors.debt(context) : AppColors.amber).withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.event_rounded, size: 16, color: isLate ? AppColors.debt(context) : const Color(0xFFB57A1E)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      context.t(isLate ? 'due_late' : 'due_on', {'d': dateText(due, lang)}),
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: isLate ? AppColors.debt(context) : const Color(0xFFB57A1E)),
                    ),
                  ),
                ]),
              ),
            ],
            if (c.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(c.note, style: TextStyle(fontSize: 13.5, color: Theme.of(context).hintColor)),
            ],
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (!c.side.isSupplier) _Action(key: const Key('remind'), icon: Icons.chat_rounded, text: context.t('remind'), onTap: onRemind, color: const Color(0xFF1E8A57)),
              _Action(key: const Key('statement'), icon: Icons.receipt_long_rounded, text: context.t('statement'), onTap: onStatement),
              if (c.owes) _Action(key: const Key('set-due'), icon: Icons.event_rounded, text: context.t(due == null ? 'due_set' : 'due_change'), onTap: onDue),
              if (c.phone.trim().isNotEmpty)
                _Action(
                  key: const Key('call'),
                  icon: Icons.call_rounded,
                  text: context.t('call'),
                  onTap: () => openExternal(Uri(scheme: 'tel', path: latinDigits(c.phone).replaceAll(RegExp(r'[^\d+]'), ''))),
                ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final Color? color;
  const _Action({super.key, required this.icon, required this.text, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(10, 40), padding: const EdgeInsets.symmetric(horizontal: 12)),
        onPressed: onTap,
        icon: Icon(icon, size: 18, color: color),
        label: Text(text),
      );
}

class _DayHeader extends StatelessWidget {
  final DateTime day;
  const _DayHeader(this.day);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 16, 4),
        child: Text(dayLabel(context, day),
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Theme.of(context).hintColor)),
      );
}

class EntryTile extends StatelessWidget {
  final EntryLine line;
  final Side side;
  final VoidCallback onTap;
  const EntryTile({super.key, required this.line, this.side = Side.customer, required this.onTap});

  String _title(BuildContext context, Entry e) {
    if (e.note.isNotEmpty) return e.note;
    final names = e.items.map((i) => i.name).where((n) => n.isNotEmpty).join(context.t('list_join'));
    return names.isNotEmpty ? names : context.ts(e.kind == EntryKind.credit ? 'credit_word' : 'payment_word', side);
  }

  @override
  Widget build(BuildContext context) {
    final e = line.entry;
    final credit = e.kind == EntryKind.credit;
    final color = credit ? AppColors.debt(context) : AppColors.pay(context);
    final hint = Theme.of(context).hintColor;
    return InkWell(
      key: Key('entry-${e.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
            child: Icon(credit ? Icons.north_east_rounded : Icons.south_west_rounded, color: color, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_title(context, e),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              Text(context.t('balance_after', {'v': moneyOf(context, line.balanceAfter, e.currency)}), style: TextStyle(fontSize: 12.5, color: hint)),
            ]),
          ),
          const SizedBox(width: 8),
          Money(credit ? e.amount : -e.amount, currency: e.currency, size: 16),
        ]),
      ),
    );
  }
}
