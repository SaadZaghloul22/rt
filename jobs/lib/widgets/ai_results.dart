import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../services/career_ai.dart';
import 'common.dart';

class MatchView extends StatelessWidget {
  final MatchResult result;
  const MatchView({super.key, required this.result});

  String get _asText => '${result.score}%\n'
      '${result.strengths.map((e) => '+ $e').join('\n')}\n'
      '${result.gaps.map((e) => '- $e').join('\n')}\n\n${result.advice}';

  @override
  Widget build(BuildContext context) {
    final color = result.score >= 70
        ? const Color(0xFF14946B)
        : result.score >= 45
            ? AppColors.warn
            : AppColors.bad;
    return AiOutput(
      text: _asText,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          SizedBox(
            width: 74,
            height: 74,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: result.score / 100,
                  strokeWidth: 7,
                  color: color,
                  backgroundColor: color.withValues(alpha: .15),
                ),
              ),
              Text('${result.score}%', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(context.t('score'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
        ]),
        if (result.strengths.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(context.t('strengths'), style: const TextStyle(fontWeight: FontWeight.w800)),
          for (final s in result.strengths) _line(Icons.check_circle, const Color(0xFF14946B), s),
        ],
        if (result.gaps.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(context.t('gaps'), style: const TextStyle(fontWeight: FontWeight.w800)),
          for (final s in result.gaps) _line(Icons.error_outline, AppColors.warn, s),
        ],
        if (result.advice.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(context.t('advice'), style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(result.advice, style: const TextStyle(height: 1.65)),
        ],
      ]),
    );
  }

  Widget _line(IconData icon, Color color, String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 3), child: Icon(icon, size: 17, color: color)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(height: 1.55))),
        ]),
      );
}

class QaView extends StatelessWidget {
  final List<QA> items;
  const QaView({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final text = [for (var i = 0; i < items.length; i++) '${i + 1}. ${items[i].q}\n${items[i].a}'].join('\n\n');
    final scheme = Theme.of(context).colorScheme;
    return AiOutput(
      text: text,
      child: Column(children: [
        for (var i = 0; i < items.length; i++)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsetsDirectional.only(start: 40, bottom: 10),
              initiallyExpanded: i == 0,
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: scheme.primary.withValues(alpha: .12),
                child: Text('${i + 1}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: scheme.primary)),
              ),
              title: Text(items[i].q, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.5, fontSize: 14.5)),
              expandedAlignment: AlignmentDirectional.centerStart,
              children: [Text(items[i].a, style: const TextStyle(height: 1.7))],
            ),
          ),
      ]),
    );
  }
}
