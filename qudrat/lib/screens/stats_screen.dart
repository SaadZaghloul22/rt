import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../quiz/generators.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'home_screen.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final tried = app.totalTried;
    String? weakest;
    var low = 2.0;
    for (final e in app.stats.entries) {
      if (e.value.tried >= 3 && e.value.rate < low) {
        low = e.value.rate;
        weakest = e.key;
      }
    }
    return ListView(
      key: const Key('stats-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(children: [
          _Tile(value: context.d(tried == 0 ? '—' : '${(app.totalRight * 100 / tried).round()}%'), label: context.t('accuracy')),
          const SizedBox(width: 8),
          _Tile(value: context.d('$tried'), label: context.t('answered')),
          const SizedBox(width: 8),
          _Tile(value: context.d(app.bestTest == 0 ? '—' : '${app.bestTest}%'), label: context.t('best_test')),
        ]),
        if (weakest != null) ...[
          const SizedBox(height: 10),
          Card(
            color: AppColors.gold.withValues(alpha: .14),
            child: ListTile(
              leading: const Icon(Icons.track_changes, color: AppColors.warn),
              title: Text(context.t('weakest', {'k': context.t('k_$weakest')}), style: const TextStyle(fontWeight: FontWeight.w800)),
              trailing: const Icon(Icons.play_arrow),
              onTap: () => startSession(context, kinds: [weakest!], title: context.tr('k_$weakest')),
            ),
          ),
        ],
        if (tried == 0) EmptyState(icon: Icons.insights, text: context.t('stats_empty')),
        for (final s in [...sections, ...tahSections])
          if (kinds[s]!.any((k) => app.stat(k).tried > 0)) ...[
            SectionTitle(context.t('s_$s')),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Column(children: [
                  for (final k in kinds[s]!)
                    if (app.stat(k).tried > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(children: [
                          Expanded(flex: 5, child: Text(context.t('k_$k'), style: const TextStyle(fontSize: 13.5))),
                          Expanded(
                            flex: 4,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: app.stat(k).rate,
                                minHeight: 8,
                                color: app.stat(k).rate >= .7 ? AppColors.ok : (app.stat(k).rate >= .4 ? AppColors.gold : AppColors.warn),
                                backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 64,
                            child: Text(context.d('${app.stat(k).right}/${app.stat(k).tried}'),
                                textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                          ),
                        ]),
                      ),
                ]),
              ),
            ),
          ],
        SectionTitle(context.t('tips')),
        NoteBox(context.t('tips_body'), icon: Icons.tips_and_updates_outlined),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  final String value, label;
  const _Tile({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Column(children: [
              Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
            ]),
          ),
        ),
      );
}
