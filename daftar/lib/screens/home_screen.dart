import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/ledger_db.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../services/backup.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../state/ledger.dart';
import '../widgets/ask_sheet.dart';
import '../widgets/common.dart';
import 'bulk_screen.dart';
import 'customer_form.dart';
import 'customer_screen.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  Side side = Side.customer;
  CustomerFilter filter = CustomerFilter.all;
  CustomerSort sort = CustomerSort.recent;
  List<Customer> _items = [];
  bool _loading = false;
  bool _more = true;
  bool _loaded = false;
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
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Reloads from the top, keeping as many rows as were already shown.
  Future<void> _reload() async {
    final token = ++_token;
    final db = context.read<Ledger>().db;
    final want = _items.length < LedgerDb.pageSize ? LedgerDb.pageSize : _items.length;
    final rows = await db.customers(side: side, filter: filter, sort: sort, query: _search.text, limit: want);
    if (!mounted || token != _token) return;
    setState(() {
      _items = rows;
      _more = rows.length >= want;
      _loaded = true;
    });
  }

  Future<void> _loadMore() async {
    if (_loading || !_more || !_loaded) return;
    _loading = true;
    final token = _token;
    final rows = await context.read<Ledger>().db.customers(side: side, filter: filter, sort: sort, query: _search.text, offset: _items.length);
    _loading = false;
    if (!mounted || token != _token) return;
    setState(() {
      _items = [..._items, ...rows];
      _more = rows.length >= LedgerDb.pageSize;
    });
  }

  void setSide(Side s) {
    if (s == side) return;
    _search.clear();
    setState(() {
      side = s;
      filter = CustomerFilter.all;
      _items = [];
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _reload();
  }

  void setFilter(CustomerFilter f) {
    setState(() {
      filter = f;
      _items = [];
    });
    _reload();
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      _items = [];
      _reload();
    });
  }

  Future<void> addCustomer() async {
    final id = await Navigator.of(context).push<int>(MaterialPageRoute(builder: (_) => CustomerForm(newSide: side)));
    if (id != null && mounted) openCustomer(id);
  }

  void openBulk({required bool late}) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => BulkScreen(lateOnly: late)));

  void openCustomer(int id) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerScreen(id: id)));

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final ledger = context.watch<Ledger>();
    final s = ledger.of(side);
    final empty = s.customers == 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(app.shop.isEmpty ? context.t('app') : app.shop, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (!empty && !side.isSupplier)
            IconButton(
              key: const Key('bulk-btn'),
              tooltip: context.t('bulk'),
              icon: const Icon(Icons.campaign_outlined),
              onPressed: () => openBulk(late: false),
            ),
          IconButton(
            key: const Key('reports-btn'),
            tooltip: context.t('reports'),
            icon: const Icon(Icons.insights_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReportsScreen(side: side))),
          ),
          IconButton(
            key: const Key('settings-btn'),
            tooltip: context.t('settings'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      floatingActionButton: empty
          ? null
          : FloatingActionButton.extended(
              key: const Key('add-customer'),
              onPressed: addCustomer,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: Text(context.ts('new_customer', side)),
            ),
      body: !_loaded
          ? const SizedBox.shrink()
          : empty
              ? Column(children: [SideSwitch(side: side, onChanged: setSide), Expanded(child: _Empty(side: side, onAdd: addCustomer))])
              : RefreshIndicator(
                  onRefresh: () => context.read<Ledger>().refresh(),
                  child: CustomScrollView(
                    key: const Key('home-list'),
                    controller: _scroll,
                    slivers: [
                      SliverToBoxAdapter(child: SideSwitch(side: side, onChanged: setSide)),
                      SliverToBoxAdapter(child: _SummaryCard(side: side, summary: s, other: ledger.of(side.isSupplier ? Side.customer : Side.supplier), onTap: setFilter)),
                      const SliverToBoxAdapter(child: _BackupNudge()),
                      SliverToBoxAdapter(
                        // One card at a time: the rating first, the question once that is done.
                        child: ListenableBuilder(
                          listenable: Listenable.merge([StorePrompts.card, StorePrompts.ask]),
                          builder: (_, _) => StorePrompts.card.value
                              ? const _RateCard()
                              : (StorePrompts.ask.value ? const AskCard() : const SizedBox.shrink()),
                        ),
                      ),
                      SliverToBoxAdapter(child: _searchBar(context)),
                      SliverToBoxAdapter(child: _filters(context, s)),
                      if (!side.isSupplier && (filter == CustomerFilter.owing || filter == CustomerFilter.overdue) && _items.isNotEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                            child: OutlinedButton.icon(
                              key: const Key('remind-all'),
                              onPressed: () => openBulk(late: filter == CustomerFilter.overdue),
                              icon: const Icon(Icons.campaign_rounded, color: Color(0xFF1E8A57)),
                              label: Text(context.t('remind_all')),
                            ),
                          ),
                        ),
                      if (_items.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(40),
                            child: Text(context.ts('no_results', side), textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).hintColor)),
                          ),
                        )
                      else
                        SliverList.separated(
                          itemCount: _items.length,
                          separatorBuilder: (_, _) => const Divider(indent: 76, endIndent: 16),
                          itemBuilder: (c, i) => CustomerTile(customer: _items[i], onTap: () => openCustomer(_items[i].id)),
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 96)),
                    ],
                  ),
                ),
    );
  }

  Widget _searchBar(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
        child: Row(children: [
          Expanded(
            child: TextField(
              key: const Key('search'),
              controller: _search,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: context.t('search'),
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          _onSearch('');
                          setState(() {});
                        },
                      ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          PopupMenuButton<CustomerSort>(
            key: const Key('sort'),
            tooltip: context.t('sort'),
            icon: const Icon(Icons.sort_rounded),
            initialValue: sort,
            onSelected: (v) {
              setState(() {
                sort = v;
                _items = [];
              });
              _reload();
            },
            itemBuilder: (c) => [
              for (final (v, k) in [(CustomerSort.recent, 's_recent'), (CustomerSort.highest, 's_highest'), (CustomerSort.name, 's_name')])
                CheckedPopupMenuItem(value: v, checked: sort == v, child: Text(c.tr(k))),
            ],
          ),
        ]),
      );

  Widget _filters(BuildContext context, LedgerSummary s) {
    final items = [
      (CustomerFilter.all, 'f_all', s.customers),
      (CustomerFilter.owing, 'f_owing', s.owing),
      (CustomerFilter.overdue, 'f_overdue', s.overdue),
      (CustomerFilter.settled, 'f_settled', s.customers - s.owing),
    ];
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          for (final (f, k, n) in items)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                key: Key('filter-${f.name}'),
                label: Text('${context.ts(k, side)}  $n'),
                selected: filter == f,
                onSelected: (_) => setFilter(f),
              ),
            ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  String _net(BuildContext context) {
    final v = side.isSupplier ? other.owed - summary.owed : summary.owed - other.owed;
    return '${v < 0 ? '−' : ''}${moneyOf(context, v.abs())}';
  }

  final Side side;
  final LedgerSummary summary;
  final LedgerSummary other; // the other half of the book
  final ValueChanged<CustomerFilter> onTap;
  const _SummaryCard({required this.side, required this.summary, required this.other, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final white70 = Colors.white.withValues(alpha: .78);
    final advance = [
      if (s.advance > 0) moneyOf(context, s.advance),
      for (final o in s.others.entries)
        if (o.value.advance > 0) moneyOf(context, o.value.advance, o.key),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: side.isSupplier ? const [Color(0xFF9A5230), Color(0xFF4E2413)] : const [Color(0xFF2A63A8), AppColors.inkDeep],
          ),
        ),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.ts('home_owed', side), style: TextStyle(color: white70, fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Money(s.owed, key: const Key('total-owed'), size: 34, weight: FontWeight.w800, color: Colors.white),
          ),
          if (s.others.values.any((o) => o.owed > 0))
            Wrap(spacing: 16, children: [
              for (final o in s.others.entries)
                if (o.value.owed > 0)
                  Money(o.value.owed, key: Key('total-owed-${o.key}'), currency: o.key, size: 21, weight: FontWeight.w800, color: Colors.white),
            ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _Pill(
              icon: Icons.people_alt_rounded,
              text: context.ts('home_owing', side, {'n': s.owing}),
              onTap: () => onTap(CustomerFilter.owing),
            ),
            if (s.overdue > 0)
              _Pill(
                icon: Icons.schedule_rounded,
                text: context.t('home_overdue', {'n': s.overdue}),
                color: const Color(0xFFFFC9BE),
                onTap: () => onTap(CustomerFilter.overdue),
              ),
          ]),
          const SizedBox(height: 14),
          Container(height: 1, color: Colors.white.withValues(alpha: .16)),
          const SizedBox(height: 10),
          Row(children: [
            Icon(side.isSupplier ? Icons.north_east_rounded : Icons.south_west_rounded, size: 18, color: AppColors.amber.withValues(alpha: .95)),
            const SizedBox(width: 6),
            Expanded(child: Text(context.ts('home_month', side), style: TextStyle(color: white70, fontSize: 13.5))),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Money(s.monthCollected, size: 15, color: Colors.white),
              for (final o in s.others.entries)
                if (o.value.monthCollected > 0) Money(o.value.monthCollected, currency: o.key, size: 15, color: Colors.white),
            ]),
          ]),
          // Only the shop's own currency: amounts in different currencies are never added together.
          if (s.owed > 0 && other.owed > 0) ...[
            const SizedBox(height: 8),
            Row(children: [
              Icon(Icons.balance_rounded, size: 18, color: AppColors.amber.withValues(alpha: .95)),
              const SizedBox(width: 6),
              Expanded(child: Text(context.t('home_net'), style: TextStyle(color: white70, fontSize: 13.5))),
              const SizedBox(width: 8),
              Text(_net(context), key: const Key('net'), style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
            ]),
          ],
          if (advance.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(context.ts('home_advance', side, {'v': advance.join(context.t('and_join'))}), style: TextStyle(color: white70, fontSize: 12.5)),
          ],
        ]),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;
  final VoidCallback onTap;
  const _Pill({required this.icon, required this.text, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: color ?? Colors.white),
              const SizedBox(width: 6),
              Flexible(child: Text(text, style: TextStyle(color: color ?? Colors.white, fontSize: 13, fontWeight: FontWeight.w600))),
            ]),
          ),
        ),
      );
}

class CustomerTile extends StatelessWidget {
  final Customer customer;
  final VoidCallback onTap;
  const CustomerTile({super.key, required this.customer, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = customer;
    final isLate = c.overdue(DateTime.now());
    final open = c.open;
    final hint = Theme.of(context).hintColor;
    return InkWell(
      key: Key('customer-${c.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          Avatar(c.name),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Row(children: [
                Flexible(
                  child: Text(dayLabel(context, DateTime.fromMillisecondsSinceEpoch(c.lastAt)),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: hint)),
                ),
                if (isLate) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                    decoration: BoxDecoration(color: AppColors.debt(context).withValues(alpha: .12), borderRadius: BorderRadius.circular(8)),
                    child: Text(context.t('overdue_badge'),
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.debt(context))),
                  ),
                ],
              ]),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (open.isEmpty) const Money(0, size: 16),
            for (final (currency, v) in open.take(3)) Money(v, currency: currency, size: 16),
            Text(open.length > 3 ? '+${open.length - 3}' : standing(context, c), style: TextStyle(fontSize: 12, color: hint)),
          ]),
        ]),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final Side side;
  final VoidCallback onAdd;
  const _Empty({required this.side, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(color: scheme.primary.withValues(alpha: .1), shape: BoxShape.circle),
            child: Icon(side.isSupplier ? Icons.local_shipping_rounded : Icons.menu_book_rounded, size: 56, color: scheme.primary),
          ),
          const SizedBox(height: 22),
          Text(context.ts('empty_title', side), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(context.ts('empty_body', side), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: Theme.of(context).hintColor, height: 1.6)),
          const SizedBox(height: 24),
          FilledButton.icon(
            key: const Key('add-first'),
            onPressed: onAdd,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: Text(context.ts('new_customer', side)),
          ),
          const SizedBox(height: 12),
          Text(context.t('privacy_note'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor)),
        ]),
      ),
    );
  }
}

class _BackupNudge extends StatelessWidget {
  const _BackupNudge();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final ledger = context.watch<Ledger>();
    final accounts = ledger.summary.customers + ledger.suppliers.customers;
    final age = app.backupAge();
    // Ask once there is something worth keeping: a few accounts, and no backup in a week.
    if (accounts < 3 || (age != null && age < 7)) return const SizedBox.shrink();
    final text = age == null ? context.t('backup_nudge_never') : context.t('backup_nudge', {'n': age});
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Card(
        color: AppColors.amberSoft.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? .15 : 1),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(children: [
            const Icon(Icons.cloud_upload_outlined, color: AppColors.amber),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 13.5, height: 1.5))),
            TextButton(
              key: const Key('nudge-backup'),
              onPressed: () => Backup.export(context),
              child: Text(context.t('backup_now'), textAlign: TextAlign.center),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Asks regular users, once, what they miss in the app.
class AskCard extends StatelessWidget {
  const AskCard({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Card(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('ask_title'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(context.t('ask_body'), style: TextStyle(fontSize: 13.5, color: Theme.of(context).hintColor, height: 1.5)),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(key: const Key('ask-close'), onPressed: StorePrompts.closeAsk, child: Text(context.t('later'))),
                FilledButton.tonal(
                  key: const Key('ask-open'),
                  style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
                  onPressed: () async {
                    if (await showAskSheet(context)) await StorePrompts.closeAsk();
                  },
                  child: Text(context.t('ask_open')),
                ),
              ]),
            ]),
          ),
        ),
      );
}

class _RateCard extends StatelessWidget {
  const _RateCard();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Card(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('rate_title'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(context.t('rate_body'), style: TextStyle(fontSize: 13.5, color: Theme.of(context).hintColor, height: 1.5)),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: StorePrompts.closeCard, child: Text(context.t('later'))),
                FilledButton.tonal(
                  style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
                  onPressed: () async {
                    await StorePrompts.closeCard();
                    await StorePrompts.openStore();
                  },
                  child: Text(context.t('rate_now')),
                ),
              ]),
            ]),
          ),
        ),
      );
}
