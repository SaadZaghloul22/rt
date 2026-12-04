import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../quiz/question.dart';
import '../state/app_state.dart';
import '../widgets/question_view.dart';
import 'result_screen.dart';

/// Practice shows the solution after each answer; a test is timed and marked at the end.
class SessionScreen extends StatefulWidget {
  final List<Question> questions;
  final String title;
  final Duration? timeLimit;

  /// Retrying saved mistakes: a correct answer removes the question from the list.
  final bool fromMistakes;

  const SessionScreen({super.key, required this.questions, required this.title, this.timeLimit, this.fromMistakes = false});

  bool get isTest => timeLimit != null;

  @override
  State<SessionScreen> createState() => SessionScreenState();
}

class SessionScreenState extends State<SessionScreen> {
  int index = 0;
  late final List<int?> picked = List.filled(widget.questions.length, null);
  final Set<int> checked = {};
  final Set<int> flagged = {};
  final started = DateTime.now();
  Timer? timer;
  Duration left = Duration.zero;

  @override
  void initState() {
    super.initState();
    if (widget.isTest) {
      left = widget.timeLimit!;
      timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => left -= const Duration(seconds: 1));
        if (left <= Duration.zero) finish();
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Question get q => widget.questions[index];
  bool get last => index == widget.questions.length - 1;

  void choose(int i) {
    if (!widget.isTest && checked.contains(index)) return;
    HapticFeedback.selectionClick();
    setState(() => picked[index] = i);
    if (!widget.isTest) check();
  }

  void jump(int i) => setState(() => index = i);

  void check() {
    final p = picked[index];
    if (p == null || checked.contains(index)) return;
    checked.add(index);
    final app = context.read<AppState>();
    final right = p == q.answer;
    if (right) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.mediumImpact();
    }
    app.record(q, right);
    if (right && widget.fromMistakes) app.resolveMistake(q);
    setState(() {});
  }

  void next() {
    if (last) {
      finish();
    } else {
      setState(() => index++);
    }
  }

  bool _done = false;
  void finish() {
    if (_done) return;
    _done = true;
    timer?.cancel();
    if (widget.isTest) {
      final app = context.read<AppState>();
      for (var i = 0; i < widget.questions.length; i++) {
        final p = picked[i];
        // Unanswered questions are not counted against a section's accuracy.
        if (p != null) app.record(widget.questions[i], p == widget.questions[i].answer);
      }
      final right = [for (var i = 0; i < picked.length; i++) if (picked[i] == widget.questions[i].answer) i].length;
      app.testDone((right * 100 / widget.questions.length).round());
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => ResultScreen(
        questions: widget.questions,
        picked: picked,
        elapsed: DateTime.now().difference(started),
        title: widget.title,
        wasTest: widget.isTest,
      ),
    ));
  }

  Future<void> confirmEnd() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(tx(context.read<AppState>().lang, 'end_confirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tx(context.read<AppState>().lang, 'keep_going'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tx(context.read<AppState>().lang, 'end_test'))),
        ],
      ),
    );
    if (ok == true) finish();
  }

  String clock(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.questions.length;
    final isChecked = checked.contains(index);
    final p = picked[index];
    return PopScope(
      canPop: !widget.isTest,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) confirmEnd();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            if (widget.isTest)
              IconButton(
                key: const Key('flag-btn'),
                tooltip: context.t(flagged.contains(index) ? 'unflag' : 'flag'),
                icon: Icon(flagged.contains(index) ? Icons.flag : Icons.outlined_flag, color: flagged.contains(index) ? AppColors.warn : null),
                onPressed: () => setState(() => flagged.contains(index) ? flagged.remove(index) : flagged.add(index)),
              ),
            if (widget.isTest)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: Center(
                  child: Container(
                    key: const Key('timer'),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: (left.inSeconds < 60 ? AppColors.warn : AppColors.gold).withValues(alpha: .2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(children: [
                      const Icon(Icons.timer_outlined, size: 16),
                      const SizedBox(width: 4),
                      Text(context.d(clock(left)), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ),
              ),
          ],
        ),
        body: Column(children: [
          LinearProgressIndicator(value: (index + 1) / n, minHeight: 4, color: AppColors.gold),
          if (widget.isTest)
            SizedBox(
              height: 50,
              child: ListView.separated(
                key: const Key('q-map'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                itemCount: n,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, i) {
                  final scheme = Theme.of(context).colorScheme;
                  final answered = picked[i] != null;
                  final current = i == index;
                  return InkWell(
                    key: Key('map-$i'),
                    borderRadius: BorderRadius.circular(17),
                    onTap: () => jump(i),
                    child: Container(
                      width: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: answered ? scheme.primary.withValues(alpha: current ? 1 : .75) : scheme.surfaceContainerHigh,
                        border: Border.all(
                          color: flagged.contains(i) ? AppColors.warn : (current ? AppColors.gold : Colors.transparent),
                          width: 2.2,
                        ),
                      ),
                      child: Text(context.d('${i + 1}'),
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: answered ? scheme.onPrimary : scheme.onSurface)),
                    ),
                  );
                },
              ),
            ),
          Expanded(
            child: ListView(
              key: const Key('session-list'),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Text(context.d(context.t('question_of', {'i': '${index + 1}', 'n': '$n'})),
                    style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .6))),
                const SizedBox(height: 6),
                QuestionView(
                  key: ValueKey(index),
                  question: q,
                  picked: p,
                  reveal: !widget.isTest && isChecked,
                  onPick: choose,
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(children: [
                if (widget.isTest) ...[
                  IconButton.outlined(
                    onPressed: index > 0 ? () => setState(() => index--) : null,
                    icon: const Icon(Icons.arrow_back),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: FilledButton(
                    key: const Key('next-btn'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: widget.isTest || isChecked ? next : null,
                    child: Text(context.t(last ? 'finish' : 'next')),
                  ),
                ),
                if (widget.isTest) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(onPressed: confirmEnd, child: Text(context.t('end_test'))),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
