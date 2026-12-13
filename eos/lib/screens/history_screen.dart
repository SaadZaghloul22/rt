import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/eos_math.dart';
import '../core/format.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/result_card.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final list = s.history;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('history'))),
      body: list.isEmpty
          ? Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.bookmarks_outlined, size: 56, color: scheme.primary.withValues(alpha: .5)),
                const SizedBox(height: 10),
                Text(context.t('empty_history'), style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final x = list[i];
                final cur = context.t(countryInfo[x.country]!.currency);
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 6, 4, 6),
                    leading: Text(countryInfo[x.country]!.flag, style: const TextStyle(fontSize: 26)),
                    title: Text('${moneyIn(x.country, x.total)} $cur', textDirection: TextDirection.ltr, textAlign: TextAlign.start,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                    subtitle: Text(
                      '${date(x.start, s.lang)} - ${date(x.end, s.lang)}\n${serviceText(context, x.gratuity.service)} · ${context.t(reasonKey(x.country, x.reason)).split('(').first.trim()}',
                      style: const TextStyle(height: 1.5),
                    ),
                    isThreeLine: true,
                    onTap: () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (_) => DraggableScrollableSheet(
                        expand: false,
                        initialChildSize: .8,
                        builder: (_, sc) => ListView(
                          controller: sc,
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          children: [ResultCard(saved: x), const SizedBox(height: 10), ShareResultButton(saved: x)],
                        ),
                      ),
                    ),
                    trailing: IconButton(
                      tooltip: context.t('delete'),
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => s.remove(x.id),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
