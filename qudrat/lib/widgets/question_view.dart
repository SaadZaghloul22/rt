import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../quiz/question.dart';
import '../screens/settings_screen.dart';
import '../state/app_state.dart';
import 'common.dart';

const _letters = {'ar': ['أ', 'ب', 'ج', 'د'], 'en': ['A', 'B', 'C', 'D']};

/// A question card with its four options; [reveal] marks the answer and shows the solution.
class QuestionView extends StatelessWidget {
  final Question question;
  final int? picked;
  final bool reveal;
  final ValueChanged<int>? onPick;
  const QuestionView({super.key, required this.question, this.picked, this.reveal = false, this.onPick});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final letters = _letters[app.lang] ?? _letters['ar']!;
    final q = question;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.t('s_${q.section}'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.gold)),
            const SizedBox(height: 6),
            Text(context.d(q.text), key: const Key('q-text'), style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, height: 1.7)),
            if (q.figure != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
                child: Text(context.d(q.figure!), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, height: 1.8)),
              ),
            ],
          ]),
        ),
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < q.options.length; i++) ...[
        _Option(
          key: Key('opt-$i'),
          letter: letters[i],
          text: context.d(q.options[i]),
          state: !reveal
              ? (picked == i ? _S.picked : _S.idle)
              : (i == q.answer ? _S.right : (picked == i ? _S.wrong : _S.idle)),
          onTap: onPick == null ? null : () => onPick!(i),
        ),
        const SizedBox(height: 8),
      ],
      if (reveal) ...[
        const SizedBox(height: 4),
        Container(
          key: const Key('solution'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: (picked == q.answer ? AppColors.ok : AppColors.warn).withValues(alpha: .1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(picked == q.answer ? Icons.check_circle : Icons.cancel, color: picked == q.answer ? AppColors.ok : AppColors.warn, size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  picked == q.answer ? context.t('correct') : context.d(context.t('wrong', {'a': q.correct})),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                tooltip: context.t('report_q'),
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.flag_outlined, size: 18),
                onPressed: () => reportQuestion(context, q),
              ),
            ]),
            const SizedBox(height: 4),
            Text(context.t('solution'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            Text(context.d(q.explanation), style: const TextStyle(height: 1.75, fontSize: 14.5)),
          ]),
        ),
      ],
    ]);
  }
}

enum _S { idle, picked, right, wrong }

class _Option extends StatelessWidget {
  final String letter, text;
  final _S state;
  final VoidCallback? onTap;
  const _Option({super.key, required this.letter, required this.text, required this.state, this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (state) {
      _S.right => AppColors.ok,
      _S.wrong => AppColors.warn,
      _S.picked => scheme.primary,
      _S.idle => scheme.outlineVariant,
    };
    final filled = state != _S.idle;
    return Material(
      color: filled ? color.withValues(alpha: .1) : scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: color, width: filled ? 1.6 : 1)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: filled ? color : scheme.surfaceContainerHigh,
              child: Text(letter, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: filled ? Colors.white : scheme.onSurface)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            if (state == _S.right) const Icon(Icons.check, color: AppColors.ok),
            if (state == _S.wrong) const Icon(Icons.close, color: AppColors.warn),
          ]),
        ),
      ),
    );
  }
}

/// Compact list for result review and mistakes.
class QuestionSummary extends StatelessWidget {
  final Question q;
  final int? picked;

  /// In a result review, show what the user chose; the mistakes list leaves it out.
  final bool showPicked;
  const QuestionSummary({super.key, required this.q, this.picked, this.showPicked = true});

  @override
  Widget build(BuildContext context) {
    final right = picked == q.answer;
    return Card(
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const RoundedRectangleBorder(),
          leading: Icon(right ? Icons.check_circle : Icons.cancel, color: right ? AppColors.ok : AppColors.warn),
          title: Text(context.d(q.figure == null ? q.text : '${q.text}\n${q.figure}'), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          subtitle: !showPicked
              ? null
              : Text(
                  context.d(picked == null ? context.t('no_answer') : context.t('your_answer', {'a': q.options[picked!]})),
                  style: const TextStyle(fontSize: 12),
                ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NoteBox(context.d('${q.correct}\n${q.explanation}'), icon: Icons.lightbulb_outline, color: AppColors.ok),
          ],
        ),
      ),
    );
  }
}
