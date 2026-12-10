import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/names.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

/// One question: a name and four meanings, one of them right.
class Question {
  const Question(this.name, this.options, this.answer);
  final Name name;
  final List<String> options;
  final int answer;
}

/// [count] questions from [pool]; wrong options come from all names and never repeat the
/// right meaning (a few names share a translation in some languages).
List<Question> makeQuiz(List<Name> pool, List<Name> all, String lang, Random rnd, {int count = AppState.quizLength}) {
  final picked = [...pool]..shuffle(rnd);
  final out = <Question>[];
  for (final x in picked.take(count)) {
    final right = x.meaning(lang);
    final others = <String>{};
    final rest = [...all]..shuffle(rnd);
    for (final y in rest) {
      final m = y.meaning(lang);
      if (y.n != x.n && m != right) others.add(m);
      if (others.length == 3) break;
    }
    final options = [right, ...others]..shuffle(rnd);
    out.add(Question(x, options, options.indexOf(right)));
  }
  return out;
}

class QuizScreen extends StatefulWidget {
  final Random? random;
  const QuizScreen({super.key, this.random});

  @override
  State<QuizScreen> createState() => QuizScreenState();
}

class QuizScreenState extends State<QuizScreen> {
  late final Random rnd = widget.random ?? Random();
  List<Question>? questions;
  int at = 0;
  int? chosen;
  int score = 0;
  bool done = false;
  bool newBest = false;

  void start() {
    final app = context.read<AppState>();
    final favs = [for (final n in app.favorites) app.byNumber(n)];
    final pool = app.quizFavorites && favs.length >= 4 ? favs : app.names;
    setState(() {
      questions = makeQuiz(pool, app.names, app.lang, rnd);
      at = 0;
      chosen = null;
      score = 0;
      done = false;
      newBest = false;
    });
  }

  void pick(int i) {
    if (chosen != null) return;
    setState(() {
      chosen = i;
      if (i == questions![at].answer) score++;
    });
  }

  void next() {
    final q = questions!;
    if (at < q.length - 1) {
      setState(() {
        at++;
        chosen = null;
      });
      return;
    }
    final app = context.read<AppState>();
    setState(() {
      done = true;
      newBest = app.recordScore(score);
    });
    StorePrompts.success();
  }

  @override
  Widget build(BuildContext context) {
    final q = questions;
    if (q == null) return _start(context);
    if (done) return _result(context, q.length);
    return _question(context, q);
  }

  Widget _start(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final canFav = app.favorites.length >= 4;
    return ListView(
      key: const Key('quiz-start'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const RateCard(),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(colors: [AppColors.indigo, AppColors.indigoDeep], begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: Column(children: [
            const Icon(Icons.emoji_events_outlined, color: AppColors.gold, size: 44),
            const SizedBox(height: 6),
            Text(context.t('quiz_title'), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(context.t('quiz_sub'), textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: .85), height: 1.5)),
            if (app.best > 0) ...[
              const SizedBox(height: 10),
              Text(context.t('best', {'s': '${app.best}', 'n': '${AppState.quizLength}'}),
                  key: const Key('best'), style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800)),
            ],
          ]),
        ),
        SectionTitle(context.t('quiz_scope')),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            key: const Key('scope'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, label: Text(context.t('scope_all'))),
              ButtonSegment(value: true, label: Text(context.t('scope_fav')), enabled: canFav),
            ],
            selected: {app.quizFavorites && canFav},
            onSelectionChanged: (s) => app.setQuizFavorites(s.first),
          ),
        ),
        if (!canFav) ...[
          const SizedBox(height: 8),
          Text(context.t('scope_fav_few'), style: TextStyle(fontSize: 12.5, color: cs.onSurface.withValues(alpha: .65))),
        ],
        const SizedBox(height: 20),
        FilledButton.icon(
          key: const Key('quiz-go'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w800)),
          onPressed: start,
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(context.t('quiz_start')),
        ),
      ],
    );
  }

  Widget _question(BuildContext context, List<Question> q) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final cur = q[at];
    return ListView(
      key: const Key('quiz-question'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(children: [
          Expanded(child: Text(context.t('quiz_q', {'i': '${at + 1}', 'n': '${q.length}'}), style: const TextStyle(fontWeight: FontWeight.w800))),
          Icon(Icons.check_circle, size: 18, color: cs.primary),
          const SizedBox(width: 4),
          Text('$score', key: const Key('live-score'), style: TextStyle(fontWeight: FontWeight.w800, color: cs.primary)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: (at + (chosen == null ? 0 : 1)) / q.length, minHeight: 6, color: AppColors.gold, backgroundColor: cs.surfaceContainerHighest),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(children: [
              Text(context.t('quiz_which'), style: TextStyle(color: cs.onSurface.withValues(alpha: .7), fontWeight: FontWeight.w700)),
              FittedBox(child: Text(cur.name.ar, key: const Key('quiz-name'), style: nameStyle(50, color: cs.primary))),
              if (app.lang != 'ar') Text(cur.name.lat, style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < cur.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Option(
              key: Key('opt-$i'),
              text: cur.options[i],
              state: chosen == null
                  ? _OptState.idle
                  : i == cur.answer
                      ? _OptState.right
                      : i == chosen
                          ? _OptState.wrong
                          : _OptState.dim,
              onTap: () => pick(i),
            ),
          ),
        if (chosen != null) ...[
          const SizedBox(height: 4),
          Text(
            chosen == cur.answer ? context.t('correct') : context.t('wrong', {'a': cur.options[cur.answer]}),
            key: const Key('feedback'),
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w800, color: chosen == cur.answer ? AppColors.good : AppColors.warn),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('quiz-next'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            onPressed: next,
            child: Text(context.t(at < q.length - 1 ? 'next' : 'finish')),
          ),
        ],
      ],
    );
  }

  Widget _result(BuildContext context, int n) {
    final app = context.watch<AppState>();
    final ratio = score / n;
    final fb = ratio >= .9 ? 'fb_great' : (ratio >= .6 ? 'fb_good' : 'fb_try');
    return ListView(
      key: const Key('quiz-result'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const RateCard(),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(colors: [AppColors.indigo, AppColors.indigoDeep], begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: Column(children: [
            Icon(ratio >= .6 ? Icons.emoji_events : Icons.menu_book_outlined, color: AppColors.gold, size: 52),
            const SizedBox(height: 6),
            Text(context.t('result', {'s': '$score', 'n': '$n'}),
                key: const Key('score'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(context.t(fb), textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: .9), fontSize: 15)),
            const SizedBox(height: 8),
            Text(context.t('best', {'s': '${app.best}', 'n': '${AppState.quizLength}'}), style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800)),
          ]),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          key: const Key('quiz-again'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: start,
          icon: const Icon(Icons.replay),
          label: Text(context.t('again')),
        ),
      ],
    );
  }
}

enum _OptState { idle, right, wrong, dim }

class _Option extends StatelessWidget {
  final String text;
  final _OptState state;
  final VoidCallback onTap;
  const _Option({super.key, required this.text, required this.state, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (Color bg, Color border, IconData? icon) = switch (state) {
      _OptState.right => (AppColors.good.withValues(alpha: .14), AppColors.good, Icons.check_circle),
      _OptState.wrong => (AppColors.warn.withValues(alpha: .14), AppColors.warn, Icons.cancel),
      _OptState.dim => (cs.surface, cs.outlineVariant, null),
      _OptState.idle => (cs.surface, cs.outlineVariant, null),
    };
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: border, width: state == _OptState.idle || state == _OptState.dim ? 1 : 2)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(children: [
            Expanded(
              child: Text(text,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.4, color: state == _OptState.dim ? cs.onSurface.withValues(alpha: .55) : cs.onSurface)),
            ),
            if (icon != null) Icon(icon, color: border),
          ]),
        ),
      ),
    );
  }
}
