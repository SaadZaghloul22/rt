import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/learn.dart';
import '../state/app_state.dart';

class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final items = learn[lang] ?? learn['ar']!;
    return ListView(
      key: const Key('learn-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        for (final (i, (title, body)) in items.indexed) ...[
          Card(
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: i == 1,
                shape: const RoundedRectangleBorder(),
                title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [Text(body, style: const TextStyle(height: 1.8, fontSize: 14))],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
