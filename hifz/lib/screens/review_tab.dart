import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../quran/quran.dart';
import '../state/app_state.dart';
import '../state/memory.dart';
import '../widgets/common.dart';
import 'start.dart';

class ReviewTab extends StatefulWidget {
  const ReviewTab({super.key});
  @override
  State<ReviewTab> createState() => _ReviewTabState();
}

class _ReviewTabState extends State<ReviewTab> {
  static const _few = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), t = Theme.of(context), m = app.memory, today = app.today;
    final due = m.due(app.quran, today), shown = _all ? due : due.take(_few).toList();
    final later = [for (final h in m.holds.values) if (h.due > today) h.due]..sort();
    final words = m.sessions.fold(0, (a, s) => a + s.good);
    Widget stat(int n, String key) => Expanded(
          child: Column(children: [Text('$n', style: t.textTheme.headlineSmall), Text(context.t(key), textAlign: TextAlign.center, style: t.textTheme.bodySmall)]),
        );
    return Measure(
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 16),
            child: Column(children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [stat(m.heldCount, 'st_held'), stat(m.streak(today), 'st_streak'), stat(words, 'st_words')]),
              const SizedBox(height: 16),
              _Week(days: m.daysRecited(), today: today),
            ]),
          ),
        ),
        if (due.isEmpty)
          EmptyNote(
            icon: Icons.event_available_rounded,
            title: context.t('review_empty'),
            body: context.t('review_empty_body'),
            below: later.isEmpty
                ? null
                : Text(
                    context.t('review_next', {'d': later.first - today == 1 ? tx(app.lang, 'tomorrow') : tx(app.lang, 'in_days', {'n': later.first - today})}),
                    style: t.textTheme.titleMedium,
                  ),
          )
        else ...[
          Padding(padding: const EdgeInsets.fromLTRB(4, 22, 4, 8), child: Text(context.t('today'), style: t.textTheme.titleLarge)),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              for (final (i, r) in shown.indexed) ...[if (i > 0) const Divider(), _Due(r)],
            ]),
          ),
          if (shown.length < due.length)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(onPressed: () => setState(() => _all = true), child: Text(context.t('show_rest', {'n': due.length - shown.length}))),
            ),
        ],
      ]),
    );
  }
}

class _Due extends StatelessWidget {
  const _Due(this.range);
  final Range range;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(app.rangeText(range), style: t.textTheme.titleMedium),
            Text(versesText(app.lang, range.count), style: t.textTheme.bodySmall),
          ]),
        ),
        FilledButton.tonal(
          key: Key('due-${range.code}'),
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => startRecital(context, range),
          child: Text(context.t('recite_btn')),
        ),
      ]),
    );
  }
}

/// The last seven days: filled when he recited.
class _Week extends StatelessWidget {
  const _Week({required this.days, required this.today});
  final Set<int> days;
  final int today;
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme, names = MaterialLocalizations.of(context).narrowWeekdays;
    return Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
      for (var d = today - 6; d <= today; d++)
        Column(children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: days.contains(d) ? s.primary : s.surfaceContainer,
              border: d == today ? Border.all(color: s.primary, width: 2) : null,
            ),
            child: days.contains(d) ? Icon(Icons.check_rounded, size: 18, color: s.onPrimary) : null,
          ),
          const SizedBox(height: 4),
          Text(names[dateOf(d).weekday % 7], style: Theme.of(context).textTheme.bodySmall),
        ]),
    ]);
  }
}
