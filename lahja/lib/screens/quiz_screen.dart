import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ads/ads.dart';
import '../data/dialects.dart';
import '../kit/kit.dart';
import '../services/store_prompts.dart';
import '../widgets/sign.dart';
import 'home_screen.dart';

class QuizScreen extends StatefulWidget {
  final Dialect dialect;
  final SharedPreferences prefs;
  final Random? random;
  const QuizScreen({super.key, required this.dialect, required this.prefs, this.random});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late Quiz _quiz = Quiz(widget.dialect, widget.random ?? Random());
  bool _done = false;

  void _pick(int i) {
    if (_quiz.picked != null) return;
    final ok = _quiz.pick(i);
    ok ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();
    setState(() {});
  }

  Future<void> _next() async {
    if (_quiz.next()) {
      setState(() {});
      return;
    }
    setState(() => _done = true);
    final key = bestKey(widget.dialect);
    if (_quiz.percent > (widget.prefs.getInt(key) ?? -1)) await widget.prefs.setInt(key, _quiz.percent);
    if (_quiz.percent >= 60) await StorePrompts.success();
  }

  void _again() {
    Ads.onBreak();
    setState(() {
      _quiz = Quiz(widget.dialect, widget.random ?? Random());
      _done = false;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Tones.sand,
        appBar: AppBar(backgroundColor: Tones.sand, title: Text(_done ? 'النتيجة' : 'اللهجة ال${widget.dialect.adjective}ة')),
        body: SafeArea(
          child: _done
              ? _Result(dialect: widget.dialect, quiz: _quiz, onAgain: _again)
              : _QuestionView(quiz: _quiz, onPick: _pick, onNext: _next),
        ),
      );
}

class _QuestionView extends StatelessWidget {
  final Quiz quiz;
  final ValueChanged<int> onPick;
  final VoidCallback onNext;
  const _QuestionView({required this.quiz, required this.onPick, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final q = quiz.current;
    final picked = quiz.picked;
    final right = picked != null && q.options[picked] == q.answer;
    return Column(children: [
      RoadStrip(progress: quiz.index / (quiz.questions.length - 1)),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
          children: [
            Row(children: [
              Text('سؤال ${quiz.index + 1} من ${quiz.questions.length}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('صح: ${quiz.score}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Tones.ok)),
            ]),
            const SizedBox(height: 12),
            RoadSign(
              color: quiz.dialect.color,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 26),
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  q.word,
                  key: const Key('word'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: q.word.length > 18 ? 25 : 34, height: 1.45, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
              child: Text(q.fact ? 'إيه الإجابة الصح؟' : 'معناها إيه؟', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            for (final (i, o) in q.options.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _Option(
                  key: Key('opt-$i'),
                  text: o,
                  state: picked == null
                      ? null
                      : o == q.answer
                          ? true
                          : i == picked
                              ? false
                              : null,
                  dim: picked != null && o != q.answer && i != picked,
                  onTap: picked == null ? () => onPick(i) : null,
                ),
              ),
          ],
        ),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 180),
        child: picked == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
                child: Row(children: [
                  Expanded(
                    child: Text(right ? 'صح عليك!' : 'لأ، دي: ${q.answer}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: right ? Tones.ok : Tones.bad)),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(key: const Key('next'), onPressed: onNext, child: Text(quiz.last ? 'شوف النتيجة' : 'اللي بعده')),
                ]),
              ),
      ),
    ]);
  }
}

class _Option extends StatelessWidget {
  final String text;
  final bool? state;
  final bool dim;
  final VoidCallback? onTap;
  const _Option({super.key, required this.text, required this.state, required this.dim, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = switch (state) { true => Tones.ok, false => Tones.bad, null => Tones.ink };
    return Opacity(
      opacity: dim ? .5 : 1,
      child: Material(
        color: state == null ? Colors.white : Color.alphaBlend(color.withValues(alpha: .1), Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: state == null ? const Color(0xFFD9D0BE) : color, width: state == null ? 1.5 : 2.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(children: [
              Expanded(child: Text(text, style: TextStyle(fontSize: 18, height: 1.4, fontWeight: FontWeight.w600, color: color))),
              if (state != null) Icon(state! ? Icons.check_circle_rounded : Icons.cancel_rounded, color: color),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Result extends StatefulWidget {
  final Dialect dialect;
  final Quiz quiz;
  final VoidCallback onAgain;
  const _Result({required this.dialect, required this.quiz, required this.onAgain});

  @override
  State<_Result> createState() => _ResultState();
}

class _ResultState extends State<_Result> {
  final _card = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final d = widget.dialect;
    final percent = widget.quiz.percent;
    final v = verdict(d, percent);
    return ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 20), children: [
      RepaintBoundary(
        key: _card,
        child: ColoredBox(
          color: Tones.sand,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
            child: Column(children: [
              RoadSign(
                color: d.color,
                radius: 24,
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(children: [
                    Text('أهلًا بك في ${d.place}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text('$percent%', key: const Key('percent'), style: const TextStyle(fontSize: 76, height: 1.15, fontWeight: FontWeight.w800, color: Colors.white)),
                    Text(v.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, height: 1.35, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 6),
                    Text(v.line, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.5, color: Colors.white)),
                  ]),
                ),
              ),
              // The two posts that hold the sign up.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 70),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  for (var i = 0; i < 2; i++) Container(width: 12, height: 44, color: const Color(0xFF8D949C)),
                ]),
              ),
              const RoadStrip(height: 30),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('اختبر لهجتك في تطبيق «إنت أصلي؟»', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Tones.ink)),
              ),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        key: const Key('share'),
        onPressed: () => shareCard(
          _card,
          'طلعت «${v.title}» بنسبة $percent% في اختبار اللهجة. تقدر تجيب أكتر؟\n${Kit.of(context).storeUrl}',
          file: 'asli.png',
        ),
        icon: const Icon(Icons.share_rounded),
        label: const Text('ابعت اليافطة لأصحابك'),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: OutlinedButton(key: const Key('again'), style: _outlined, onPressed: widget.onAgain, child: const Text('جرّب تاني'))),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton(key: const Key('others'), style: _outlined, onPressed: () => Navigator.of(context).pop(), child: const Text('لهجة تانية')),
        ),
      ]),
    ]);
  }

  static final _outlined = OutlinedButton.styleFrom(
    minimumSize: const Size(64, 50),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w700),
  );
}
