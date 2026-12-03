import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/tariff_store.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final book = context.watch<TariffStore>().book;
    final lang = app.lang;
    if (app.history.isEmpty) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        EmptyState(icon: Icons.receipt_long_outlined, text: context.t('no_history')),
      ]);
    }
    final recent = app.history.take(8).toList().reversed.toList();
    final maxKwh = recent.map((h) => h.kwh).fold(0.0, math.max);
    final df = DateFormat.MMMd(lang);
    return ListView(
      key: const Key('history-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (recent.length > 1)
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
              child: SizedBox(
                height: 150,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (final h in recent)
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Text(fmtInt(h.kwh), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        Container(
                          height: maxKwh <= 0 ? 4 : math.max(4, 100 * h.kwh / maxKwh),
                          margin: const EdgeInsets.symmetric(horizontal: 5),
                          decoration: BoxDecoration(
                            color: identical(h, recent.last) ? AppColors.gold : Theme.of(context).colorScheme.primary.withValues(alpha: .55),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(df.format(h.at), maxLines: 1, overflow: TextOverflow.clip, style: const TextStyle(fontSize: 10)),
                      ]),
                    ),
                ]),
              ),
            ),
          ),
        const SizedBox(height: 8),
        for (final h in app.history) ...[
          Dismissible(
            key: ObjectKey(h),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: AlignmentDirectional.centerEnd,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(color: AppColors.warn.withValues(alpha: .2), borderRadius: BorderRadius.circular(18)),
              child: const Icon(Icons.delete_outline),
            ),
            onDismissed: (_) => app.removeBill(h),
            child: Card(
              child: ListTile(
                leading: Text(book?.region(h.regionId).flag ?? '', style: const TextStyle(fontSize: 24)),
                title: Text(
                  money(h.total, book?.region(h.regionId).currency(lang) ?? ''),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text('${fmt(h.kwh)} ${context.t('kwh_unit')} · ${DateFormat.yMMMd(lang).format(h.at)}'),
                trailing: IconButton(
                  tooltip: context.t('delete'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => app.removeBill(h),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Center(child: Text(context.t('history_note'), style: const TextStyle(fontSize: 12))),
      ],
    );
  }
}
