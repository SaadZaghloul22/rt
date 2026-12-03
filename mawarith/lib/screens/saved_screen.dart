import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../engine/heirs.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'result_screen.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lang = app.lang;
    if (app.saved.isEmpty) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        EmptyState(icon: Icons.bookmark_border, text: context.t('saved_empty')),
      ]);
    }
    return ListView(
      key: const Key('saved-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        for (final c in app.saved) ...[
          Card(
            child: ListTile(
              leading: Text(c.school == School.saudi ? '🇸🇦' : '🇪🇬', style: const TextStyle(fontSize: 24)),
              title: Text(
                c.counts.entries.map((e) => e.value > 1 ? '${heirName(lang, e.key, e.value)} (${e.value})' : heirName(lang, e.key)).join('، '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text([
                DateFormat.yMMMd(lang).format(c.at),
                if (c.estate.net > 0) money(c.estate.net),
              ].join(' · ')),
              trailing: IconButton(
                tooltip: context.t('delete'),
                icon: const Icon(Icons.delete_outline),
                onPressed: () => app.removeCase(c),
              ),
              onTap: () {
                app.load(c);
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ResultScreen(school: c.school, gender: c.gender, counts: c.counts, estate: c.estate),
                ));
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
