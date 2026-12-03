import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../quiz/question.dart';
import '../services/store_prompts.dart';
import '../widgets/common.dart';
import '../widgets/question_view.dart';

class ResultScreen extends StatefulWidget {
  final List<Question> questions;
  final List<int?> picked;
  final Duration elapsed;
  final String title;
  final bool wasTest;
  const ResultScreen({super.key, required this.questions, required this.picked, required this.elapsed, required this.title, this.wasTest = false});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  @override
  void initState() {
    super.initState();
    final n = widget.questions.length;
    if (n > 0 && _right * 100 / n >= 70) StorePrompts.maybeAskReview();
  }

  int get _right => [for (var i = 0; i < widget.questions.length; i++) if (widget.picked[i] == widget.questions[i].answer) i].length;

  @override
  Widget build(BuildContext context) {
    final n = widget.questions.length;
    final right = _right;
    final pctv = n == 0 ? 0 : (right * 100 / n).round();
    final msg = pctv >= 80 ? 'great' : (pctv >= 50 ? 'good' : 'weak');
    final m = widget.elapsed.inMinutes, s = widget.elapsed.inSeconds.remainder(60);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('result'))),
      body: ListView(
        key: const Key('result-list'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Card(
            color: AppColors.indigo,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: Stack(fit: StackFit.expand, children: [
                    CircularProgressIndicator(value: n == 0 ? 0 : right / n, strokeWidth: 9, color: AppColors.gold, backgroundColor: Colors.white24),
                    Center(child: Text(context.d('$pctv%'), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800))),
                  ]),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.title, style: TextStyle(color: Colors.white.withValues(alpha: .8), fontSize: 13)),
                    Text(context.d(context.t('score', {'r': '$right', 'n': '$n'})),
                        key: const Key('score'), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                    Text(context.d(context.t('time_used', {'t': '$m:${s.toString().padLeft(2, '0')}'})), style: TextStyle(color: Colors.white.withValues(alpha: .8))),
                    const SizedBox(height: 6),
                    Text(context.t(msg), style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700, height: 1.5)),
                  ]),
                ),
              ]),
            ),
          ),
          SectionTitle(context.t('review')),
          for (var i = 0; i < n; i++) ...[
            QuestionSummary(q: widget.questions[i], picked: widget.picked[i]),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          FilledButton.icon(
            icon: const Icon(Icons.home_outlined),
            label: Text(context.t('home')),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
