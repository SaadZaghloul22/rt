import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../ear/match.dart';
import '../l10n/strings.dart';
import '../quran/quran.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../state/quiz.dart';
import '../state/recital.dart';
import '../widgets/common.dart';
import '../widgets/passage_view.dart';
import 'start.dart';

enum Grade { right, hinted, slipped, short, unknown }

/// What the test is about and how long it is.
Future<void> showQuiz(BuildContext context) async {
  final app = context.read<AppState>();
  app.ear.open().catchError((_) {});
  unawaited(app.finder); // the questions are ready by the time he presses start
  final picked = await showModalBottomSheet<(List<Range>, int)>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (_) => ChangeNotifierProvider.value(value: app, child: const _Setup()),
  );
  if (picked != null && context.mounted) await startQuiz(context, picked.$1, picked.$2);
}

class _Setup extends StatefulWidget {
  const _Setup();
  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  late final AppState app = context.read<AppState>();
  late final List<Range> _held = app.memory.heldRanges(app.quran);
  late final int _verses = _held.fold(0, (a, r) => a + r.count);
  late bool _mine = _verses >= 10;
  late int _from = app.quizFrom ?? app.lastRange?.s ?? 78, _to = app.quizTo ?? app.lastRange?.s ?? 114;
  int _count = 5;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    Widget pick(String label, String key, int value, int from, int to, ValueChanged<int> set) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.t(label), style: t.textTheme.bodySmall),
            const SizedBox(height: 4),
            DropdownButtonFormField<int>(
              key: ValueKey('$key-$value-$from'),
              initialValue: value,
              isExpanded: true,
              menuMaxHeight: 380,
              style: t.textTheme.titleMedium,
              items: [for (var i = from; i <= to; i++) DropdownMenuItem(value: i, child: Text('$i. ${app.suraName(i)}', overflow: TextOverflow.ellipsis))],
              onChanged: (v) => set(v!),
            ),
          ]),
        );
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewPaddingOf(context).bottom),
      child: Measure(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.t('quiz'), style: t.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(context.t('quiz_how'), style: t.textTheme.bodyMedium),
          const SizedBox(height: 16),
          if (_verses >= 10) ...[
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [ButtonSegment(value: true, label: Text(context.t('scope_held'))), ButtonSegment(value: false, label: Text(context.t('scope_suras')))],
                selected: {_mine},
                onSelectionChanged: (v) => setState(() => _mine = v.first),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_mine)
            Text(versesText(app.lang, _verses), style: t.textTheme.titleMedium)
          else
            Row(children: [
              pick('sura_from', 'quiz-from', _from, 1, 114, (v) => setState(() {
                    _from = v;
                    if (_to < v) _to = v;
                  })),
              const SizedBox(width: 12),
              pick('sura_to', 'quiz-to', _to, _from, 114, (v) => setState(() => _to = v)),
            ]),
          const SizedBox(height: 16),
          Text(context.t('quiz_count'), style: t.textTheme.bodySmall),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [for (final n in const [5, 10, 20]) ButtonSegment(value: n, label: Text('$n'))],
              selected: {_count},
              onSelectionChanged: (v) => setState(() => _count = v.first),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('quiz-go'),
              icon: const Icon(Icons.mic_none_rounded),
              label: Text(context.t('quiz_start')),
              onPressed: () {
                if (!_mine) app.quizOn(_from, _to);
                Navigator.of(context).pop((_mine ? _held : [for (var s = _from; s <= _to; s++) Range(s, 1, app.quran.sura(s).count)], _count));
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key, required this.scope, required this.count});
  final List<Range> scope;
  final int count;
  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> with WidgetsBindingObserver {
  late final AppState app = context.read<AppState>();
  Quiz? _quiz;
  Ask? _now;
  Recital? r;
  final _answers = <(Ask, Grade)>[];
  bool _over = false, _gaveUp = false, _away = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    final f = await app.finder;
    if (!mounted) return;
    _quiz = Quiz(f, widget.scope);
    setState(_next);
  }

  void _next() {
    _drop();
    final a = _answers.length < widget.count ? _quiz!.next() : null;
    if (a == null) {
      _over = true;
      if (_answers.isNotEmpty && _answers.every((a) => a.$2 == Grade.right)) StorePrompts.success();
      return;
    }
    _now = a;
    _gaveUp = false;
    r = Recital(ear: app.ear, vocab: app.vocab, text: a.text, given: a.given, endsItself: true, onSlip: app.slipped)..addListener(_changed);
    unawaited(r!.start());
  }

  void _drop() {
    r?.removeListener(_changed);
    r?.dispose();
    r = null;
  }

  bool _graded = false;
  void _changed() {
    if (!mounted) return;
    final r = this.r!;
    if (r.phase == Phase.done && !_graded) {
      _graded = true;
      _answers.add((_now!, _grade(r)));
    }
    if (r.phase != Phase.done) _graded = false;
    setState(() {});
  }

  Grade _grade(Recital r) {
    final a = _now!, marks = r.judged!.state.sublist(a.given);
    final off = marks.any((m) => m.off) || r.mended.isNotEmpty, left = marks.any((m) => m == Mark.none), silent = marks.every((m) => m == Mark.none);
    app.record(a.text, r.judged!.state, {...r.helped, ...r.mended});
    final g = _gaveUp || silent
        ? Grade.unknown
        : off
            ? Grade.slipped
            : left
                ? Grade.short
                : r.helped.isNotEmpty
                    ? Grade.hinted
                    : Grade.right;
    if (g == Grade.unknown || g == Grade.short) app.lapse(a.text.range.s, a.text.spots[a.given].ayah);
    if (app.reminderOn) armReminder(app).catchError((_) {});
    return g;
  }

  void _dontKnow() {
    _gaveUp = true;
    r!.finish();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // the microphone is silent in the background: when he comes back he gets another question instead of this one
    if (state == AppLifecycleState.paused && r?.phase == Phase.listening) {
      _drop();
      _away = true;
    } else if (state == AppLifecycleState.resumed && _away) {
      _away = false;
      setState(_next);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _drop();
    super.dispose();
  }

  Future<void> _leave() async {
    final nav = Navigator.of(context), lang = app.lang;
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tx(lang, 'quit_title')),
        content: Text(tx(lang, 'quit_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tx(lang, 'quit'))),
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tx(lang, 'quit_no'))),
        ],
      ),
    );
    if (go == true && mounted) nav.pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _over || r == null,
        onPopInvokedWithResult: (did, _) {
          if (!did) _leave();
        },
        child: _over
            ? _result(context)
            : r == null
                ? Scaffold(appBar: AppBar(), body: Center(child: Text(context.t('q_loading'), style: Theme.of(context).textTheme.bodyLarge)))
                : _question(context),
      );

  Widget _question(BuildContext context) {
    final t = Theme.of(context), s = t.colorScheme, tones = Tones.of(context), r = this.r!, a = _now!, size = context.select<AppState, double>((a) => a.size);
    final done = r.phase == Phase.done, on = r.phase == Phase.listening, failed = r.phase == Phase.failed, n = _answers.length + (done ? 0 : 1);
    final grade = done ? _answers.last.$2 : null;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('q_of', {'a': n, 'b': widget.count}), key: const Key('q-of')), actions: const [AlertButton(), SizedBox(width: 6)]),
      body: SafeArea(
        child: Column(children: [
          Measure(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Fill(_answers.length / widget.count, height: 8, strong: true),
                const SizedBox(height: 12),
                if (done) ...[
                  Text(context.t(_gradeName(grade!)), key: const Key('grade'), style: t.textTheme.headlineSmall?.copyWith(color: _gradeColor(grade, tones))),
                  Text(app.rangeText(a.text.range), style: t.textTheme.bodyMedium?.copyWith(color: s.onSurfaceVariant)),
                ] else
                  Row(children: [
                    Expanded(
                      child: Text(
                        context.t(failed ? 'fail_${r.error}' : r.phase == Phase.opening ? 'opening' : !on ? 'checking' : r.tooQuiet ? 'quiet' : 'q_go'),
                        style: t.textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(width: 64, child: ValueListenableBuilder(valueListenable: r.level, builder: (_, v, _) => Fill(v, height: 8))),
                  ]),
              ]),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              child: Measure(
                child: ValueListenableBuilder(
                  valueListenable: r.helpedCount,
                  builder: (_, _, _) => PassageView(
                    key: ValueKey('q$n'),
                    text: a.text,
                    marks: done ? [for (final m in r.judged!.state) ValueNotifier(m)] : r.live,
                    size: size,
                    cover: done ? (_) => false : (i) => i >= a.given && !r.helped.contains(i),
                    pale: done,
                    mended: done ? r.mended : const {},
                  ),
                ),
              ),
            ),
          ),
          Foot(
            child: done || failed
                ? SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('q-next'),
                      onPressed: () => setState(_next),
                      child: Text(context.t(failed ? 'retry' : _answers.length < widget.count ? 'q_next' : 'q_result')),
                    ),
                  )
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      Expanded(child: OutlinedButton(key: const Key('q-hint'), onPressed: on ? r.hint : null, child: Text(context.t('hint')))),
                      const SizedBox(width: 10),
                      Expanded(child: OutlinedButton(key: const Key('q-unknown'), onPressed: on ? _dontKnow : null, child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t('q_unknown'))))),
                    ]),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const Key('q-finish'),
                        onPressed: on ? r.finish : null,
                        child: r.phase == Phase.checking
                            ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.6, color: s.primary))
                            : Text(context.t('finish')),
                      ),
                    ),
                  ]),
          ),
        ]),
      ),
    );
  }

  static String _gradeName(Grade g) => switch (g) {
        Grade.right => 'q_right',
        Grade.hinted => 'q_hint',
        Grade.slipped => 'q_wrong',
        Grade.short => 'q_short',
        Grade.unknown => 'q_gave',
      };
  static Color _gradeColor(Grade g, Tones t) => switch (g) { Grade.right => t.good, Grade.hinted || Grade.short => t.near, _ => t.bad };

  Widget _result(BuildContext context) {
    final t = Theme.of(context), tones = Tones.of(context), right = _answers.where((a) => a.$2 == Grade.right).length, all = _answers.isNotEmpty && right == _answers.length;
    if (_answers.isEmpty) {
      return Scaffold(appBar: AppBar(), body: SafeArea(child: Measure(child: EmptyNote(icon: Icons.quiz_outlined, title: context.t('quiz'), body: context.t('quiz_few')))));
    }
    return Scaffold(
      appBar: AppBar(title: Text(context.t('q_result'))),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              Measure(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.t(all ? 'q_all' : 'q_some'), style: t.textTheme.titleMedium),
                  Text(context.t('q_score', {'a': right, 'b': _answers.length}), key: const Key('score'), style: t.textTheme.headlineSmall?.copyWith(fontSize: 44, color: t.colorScheme.primary)),
                  const SizedBox(height: 8),
                  Text(context.t('q_tap'), style: t.textTheme.bodySmall),
                  const SizedBox(height: 14),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: [
                      for (final (i, (a, g)) in _answers.indexed) ...[
                        if (i > 0) const Divider(indent: 16, endIndent: 16),
                        ListTile(
                          key: Key('answer-$i'),
                          leading: Icon(g == Grade.right ? Icons.check_circle_outline_rounded : g == Grade.hinted ? Icons.lightbulb_outline_rounded : Icons.cancel_outlined, color: _gradeColor(g, tones)),
                          title: Text(app.rangeText(a.text.range), style: t.textTheme.titleMedium),
                          subtitle: Text(context.t(g == Grade.unknown ? 'q_unknown' : _gradeName(g)), style: t.textTheme.bodySmall),
                          onTap: () => startRecital(context, a.text.range),
                        ),
                      ],
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
          Foot(
            child: Row(children: [
              OutlinedButton(key: const Key('quiz-done'), onPressed: () => Navigator.of(context).pop(), child: Text(context.t('done'))),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  key: const Key('quiz-again'),
                  onPressed: () => setState(() {
                    _answers.clear();
                    _over = false;
                    _quiz = Quiz(_quiz!.finder, widget.scope);
                    _next();
                  }),
                  child: Text(context.t('q_again')),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
