import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../l10n/strings.dart';
import '../main.dart';
import '../state/app_state.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    if (app.saved.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.bookmarks_outlined, size: 56, color: cs.primary.withValues(alpha: .5)),
            const SizedBox(height: 12),
            Text(context.t('history_empty'), textAlign: TextAlign.center, style: const TextStyle(height: 1.6)),
          ]),
        ),
      );
    }
    final df = DateFormat.yMMMd(app.lang).add_jm();
    return ListView.separated(
      key: const Key('history-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      itemCount: app.saved.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        if (i == app.saved.length) {
          return TextButton.icon(
            icon: const Icon(Icons.delete_sweep_outlined),
            label: Text(context.t('clear_history')),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  content: Text(ctx.t('clear_history_q')),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('cancel'))),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.t('delete'))),
                  ],
                ),
              );
              if (ok == true) app.clearSaved();
            },
          );
        }
        final s = app.saved[i];
        String m(double v) => moneyCur(v, s.decimals, s.currency);
        final due = s.zakat > 0;
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 6, 4, 6),
            leading: CircleAvatar(
              backgroundColor: (due ? cs.primary : cs.outline).withValues(alpha: .12),
              child: Icon(due ? Icons.volunteer_activism : Icons.remove_done, color: due ? cs.primary : cs.outline),
            ),
            title: Text(due ? m(s.zakat) : context.t('not_due_short'), style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('${context.t('net')}: ${m(s.net)}\n${df.format(s.at)}', style: const TextStyle(height: 1.5)),
            isThreeLine: true,
            trailing: IconButton(
              tooltip: context.t('delete'),
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                app.deleteSaved(i);
                messengerKey.currentState?.showSnackBar(SnackBar(content: Text(context.tr('deleted'))));
              },
            ),
          ),
        );
      },
    );
  }
}
