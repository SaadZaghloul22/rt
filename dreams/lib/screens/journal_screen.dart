import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/dictionary.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'entry_screen.dart';
import 'interpret_screen.dart';

/// Saved dreams with their readings, and favourite entries.
class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final dict = context.watch<DictionaryStore>().dict;
    final favs = dict == null ? const <Entry>[] : [for (final r in app.favorites) ?dict.byRef(r)];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(context.t('journal_sub'), style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .65))),
        const SizedBox(height: 10),
        SegmentedButton<int>(
          segments: [
            ButtonSegment(value: 0, label: Text('${context.t('dreams')} (${app.journal.length})'), icon: const Icon(Icons.nights_stay_outlined)),
            ButtonSegment(value: 1, label: Text('${context.t('favorites')} (${favs.length})'), icon: const Icon(Icons.star_border_rounded)),
          ],
          selected: {_tab},
          onSelectionChanged: (s) => setState(() => _tab = s.first),
        ),
        const SizedBox(height: 12),
        if (_tab == 0) ...[
          if (app.journal.isEmpty) EmptyState(icon: Icons.nights_stay_outlined, text: context.t('journal_empty')),
          for (final r in app.journal) _DreamTile(record: r),
        ] else ...[
          if (favs.isEmpty) EmptyState(icon: Icons.star_border_rounded, text: context.t('fav_empty')),
          for (final e in favs)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: EntryTile(
                entry: e,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EntryScreen(entry: e))),
              ),
            ),
        ],
      ],
    );
  }
}

class _DreamTile extends StatelessWidget {
  final DreamRecord record;
  const _DreamTile({required this.record});

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final date = DateFormat.yMMMd(app.lang).add_jm().format(record.at);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Dismissible(
        key: ValueKey(record.id),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: AlignmentDirectional.centerEnd,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(color: Colors.red.shade400, borderRadius: BorderRadius.circular(18)),
          child: const Icon(Icons.delete_outline, color: Colors.white),
        ),
        onDismissed: (_) {
          app.deleteDream(record.id);
          final m = ScaffoldMessenger.of(context);
          m.hideCurrentSnackBar();
          m.showSnackBar(SnackBar(
            content: Text(context.tr('deleted')),
            action: SnackBarAction(label: context.tr('undo'), onPressed: () => app.saveDream(record)),
          ));
        },
        child: Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => InterpretScreen(record: record))),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(record.reading == null ? Icons.edit_note : Icons.auto_awesome,
                      size: 18, color: record.reading == null ? null : AppColors.gold),
                  const SizedBox(width: 6),
                  Expanded(child: Text(date, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                ]),
                const SizedBox(height: 6),
                Text(record.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.6)),
                const SizedBox(height: 4),
                Text(
                  record.reading?.summary ?? context.t('no_reading'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .6)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
