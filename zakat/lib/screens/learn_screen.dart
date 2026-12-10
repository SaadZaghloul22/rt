import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../widgets/common.dart';

const learnTopics = [
  ('nisab', Icons.balance),
  ('hawl', Icons.event_repeat),
  ('what', Icons.checklist),
  ('gold', Icons.savings_outlined),
  ('jewelry', Icons.diamond_outlined),
  ('debts', Icons.remove_circle_outline),
  ('solar', Icons.wb_sunny_outlined),
  ('recipients', Icons.volunteer_activism_outlined),
  ('fitr', Icons.rice_bowl_outlined),
];

class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context) => ListView(
        key: const Key('learn-list'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          for (final (key, icon) in learnTopics)
            Card(
              child: ExpansionTile(
                key: PageStorageKey('learn-$key'),
                leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
                title: Text(context.t('l_${key}_t'), style: const TextStyle(fontWeight: FontWeight.w800)),
                shape: const Border(),
                collapsedShape: const Border(),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [Text(context.t('l_${key}_b'), style: const TextStyle(height: 1.8))],
              ),
            ),
          const SizedBox(height: 8),
          NoteBox(context.t('disclaimer'), icon: Icons.gavel_outlined),
        ],
      );
}
