import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../state/ledger.dart';
import '../widgets/common.dart';
import 'customer_screen.dart';
import 'home_screen.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => ReportsScreenState();
}

class ReportsScreenState extends State<ReportsScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  MonthTotals? totals;
  List<Customer> top = [];
  List<Customer> overdueList = [];
  int _seen = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rev = Provider.of<Ledger>(context).revision;
    if (rev != _seen) {
      _seen = rev;
      _load();
    }
  }

  Future<void> _load() async {
    final db = context.read<Ledger>().db;
    final m = month;
    final t = await db.monthTotals(m);
    final tp = await db.customers(filter: CustomerFilter.owing, sort: CustomerSort.highest, limit: 10);
    final lt = await db.customers(filter: CustomerFilter.overdue, sort: CustomerSort.highest, limit: 10);
    if (!mounted || m != month) return;
    setState(() {
      totals = t;
      top = tp;
      overdueList = lt;
    });
  }

  void shift(int by) {
    setState(() => month = DateTime(month.year, month.month + by));
    _load();
  }

  void open(Customer c) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerScreen(id: c.id)));

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = totals;
    final now = DateTime.now();
    final isCurrent = month.year == now.year && month.month == now.month;
    final rate = t == null || t.given + t.collected == 0 || t.given == 0 ? null : (t.collected / t.given * 100).clamp(0, 999).round();
    return Scaffold(
      appBar: AppBar(title: Text(context.t('reports'))),
      body: ListView(
        key: const Key('reports-list'),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              IconButton(tooltip: context.t('prev_month'), onPressed: () => shift(-1), icon: const Icon(Icons.chevron_left_rounded)),
              Expanded(
                child: Text(monthText(month, app.lang), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
              IconButton(
                tooltip: context.t('next_month'),
                onPressed: isCurrent ? null : () => shift(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ]),
          ),
          if (t != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(children: [
                Row(children: [
                  Expanded(child: _Stat(label: context.t('r_given'), value: t.given, color: AppColors.debt(context), icon: Icons.north_east_rounded)),
                  const SizedBox(width: 10),
                  Expanded(child: _Stat(label: context.t('r_collected'), value: t.collected, color: AppColors.pay(context), icon: Icons.south_west_rounded)),
                ]),
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    title: Text(context.t('r_net')),
                    subtitle: Text([
                      context.t('r_entries', {'n': t.entries}),
                      if (rate != null) context.t('r_rate', {'p': '$rate%'}),
                    ].join('  •  ')),
                    trailing: Text(
                      '${t.net > 0 ? '+' : (t.net < 0 ? '−' : '')}${moneyOf(context, t.net.abs())}',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: t.net > 0 ? AppColors.debt(context) : AppColors.pay(context)),
                    ),
                  ),
                ),
                if (t.entries == 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(context.t('r_month_empty'), style: TextStyle(color: Theme.of(context).hintColor)),
                  ),
              ]),
            ),
          if (overdueList.isNotEmpty) ...[
            SectionTitle(context.t('r_overdue')),
            for (final c in overdueList) CustomerTile(customer: c, onTap: () => open(c)),
          ],
          SectionTitle(context.t('r_top')),
          if (top.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Text(context.t('r_none'), style: TextStyle(color: Theme.of(context).hintColor)),
            )
          else
            for (final c in top) CustomerTile(customer: c, onTap: () => open(c)),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  final IconData icon;
  const _Stat({required this.label, required this.value, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: TextStyle(fontSize: 13, color: Theme.of(context).hintColor, fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Money(value, size: 20, weight: FontWeight.w800, color: color),
            ),
          ]),
        ),
      );
}
