import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/question_view.dart';
import 'session_screen.dart';

class MistakesScreen extends StatelessWidget {
  const MistakesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.mistakes.isEmpty) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        EmptyState(icon: Icons.task_alt, text: context.t('mistakes_empty')),
      ]);
    }
    return ListView(
      key: const Key('mistakes-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              key: const Key('redo-mistakes'),
              icon: const Icon(Icons.replay),
              label: Text(context.d(context.t('redo_mistakes', {'n': '${app.mistakes.length.clamp(0, 10)}'}))),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => SessionScreen(questions: app.mistakes.take(10).toList(), title: context.tr('tab_mistakes'), fromMistakes: true),
              )),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: app.clearMistakes, child: Text(context.t('clear_all'))),
        ]),
        const SizedBox(height: 10),
        for (final q in app.mistakes) ...[
          QuestionSummary(q: q, showPicked: false),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
