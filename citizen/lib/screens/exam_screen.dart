import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../ads/ads.dart';
import '../data/bank.dart';
import '../data/study.dart';
import '../services/store_prompts.dart';
import '../services/voice.dart';
import 'common.dart';
import 'practice_screen.dart';
import 'question_card.dart';

/// 33 questions in 60 minutes, in German only, like the real booklet.
class ExamScreen extends StatefulWidget {
  final Study study;
  final Voice voice;
  final Random? random;
  const ExamScreen({super.key, required this.study, required this.voice, this.random});

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  static const _cell = 44.0;
  late final List<Question> _questions = widget.study.exam(widget.random ?? Random());
  late final List<int?> _answers = List.filled(_questions.length, null);
  late final DateTime _end = widget.study.now().add(const Duration(minutes: Study.examMinutes));
  final _scroll = ScrollController(), _strip = ScrollController();
  Timer? _clock;
  int _at = 0;
  Duration _left = const Duration(minutes: Study.examMinutes);
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      final left = _end.difference(widget.study.now());
      if (left <= Duration.zero) return _finish();
      setState(() => _left = left);
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    widget.voice.stop();
    _scroll.dispose();
    _strip.dispose();
    super.dispose();
  }

  void _go(int i) {
    widget.voice.stop();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_strip.hasClients) {
      // Keep the current number in sight.
      final at = (i * _cell - _strip.position.viewportDimension / 2 + _cell).clamp(0.0, _strip.position.maxScrollExtent);
      _strip.animateTo(at, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
    setState(() => _at = i.clamp(0, _questions.length - 1));
  }

  Future<bool> _sure(String title, String text, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          content: Text(text, style: const TextStyle(fontSize: 16, height: 1.6)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('أكمل الامتحان')),
            FilledButton(key: const Key('sure'), onPressed: () => Navigator.pop(c, true), child: Text(yes)),
          ],
        ),
      ) ??
      false;

  Future<void> _submit() async {
    final open = _answers.where((a) => a == null).length;
    if (open > 0 && !await _sure('تسليم الامتحان؟', open == 1 ? 'بقي سؤال واحد بلا إجابة.' : 'بقيت أسئلة بلا إجابة، عددها $open.', 'سلّم')) return;
    if (mounted) _finish();
  }

  void _finish() {
    if (_closed) return;
    _closed = true;
    _clock?.cancel();
    var right = 0;
    for (final (i, q) in _questions.indexed) {
      final ok = _answers[i] == q.right;
      if (ok) right++;
      if (_answers[i] != null) widget.study.answered(q.id, ok);
    }
    widget.study.finished(true, right, _questions.length);
    if (right >= Study.examPass) StorePrompts.success();
    Ads.onBreak();
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => ExamResult(study: widget.study, voice: widget.voice, questions: _questions, answers: _answers)));
  }

  @override
  Widget build(BuildContext context) {
    final q = _questions[_at], n = _questions.length;
    final time = '${_left.inMinutes.toString().padLeft(2, '0')}:${(_left.inSeconds % 60).toString().padLeft(2, '0')}';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        final nav = Navigator.of(context);
        if (await _sure('الخروج من الامتحان؟', 'لن تُحفظ إجاباتك.', 'اخرج')) nav.pop();
      },
      child: Scaffold(
        backgroundColor: Pal.paper,
        appBar: bar('امتحان تجريبي', bottom: RoundLine(_answers.where((a) => a != null).length / n), actions: [
          Center(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 16),
              child: Row(children: [
                const Icon(Icons.timer_outlined, size: 19, color: Pal.gold),
                const SizedBox(width: 5),
                Text(time, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: _left.inMinutes < 5 ? const Color(0xFFFFA59B) : Pal.gold)),
              ]),
            ),
          ),
        ]),
        body: Column(children: [
          SizedBox(
            height: 54,
            child: ListView.builder(
              controller: _strip,
              itemExtent: _cell,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: n,
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Material(
                  color: i == _at ? Pal.navy : _answers[i] != null ? const Color(0xFFCFD8E6) : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    key: Key('to-$i'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _go(i),
                    child: Center(child: Text('${i + 1}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: i == _at ? Colors.white : Pal.ink))),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
              QuestionCard(
                question: q,
                voice: widget.voice,
                arabic: false,
                label: q.ofState ? 'سؤال ${_at + 1} من $n · سؤال ولايتك' : 'سؤال ${_at + 1} من $n',
                chosen: _answers[_at],
                onChoose: (i) => setState(() => _answers[_at] = i),
              ),
            ]),
          ),
        ]),
        bottomNavigationBar: Foot(
          child: Row(children: [
            Expanded(child: OutlinedButton(key: const Key('before'), style: outlined(), onPressed: _at == 0 ? null : () => _go(_at - 1), child: const Text('السابق'))),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _at + 1 < n
                  ? FilledButton(key: const Key('next'), style: filled(), onPressed: () => _go(_at + 1), child: const Text('التالي'))
                  : FilledButton(key: const Key('submit'), style: filled(Pal.green), onPressed: _submit, child: const Text('سلّم الامتحان')),
            ),
          ]),
        ),
      ),
    );
  }
}

class ExamResult extends StatelessWidget {
  final Study study;
  final Voice voice;
  final List<Question> questions;
  final List<int?> answers;
  const ExamResult({super.key, required this.study, required this.voice, required this.questions, required this.answers});

  @override
  Widget build(BuildContext context) {
    final wrong = [for (final (i, q) in questions.indexed) if (answers[i] != q.right) (q, answers[i])];
    final right = questions.length - wrong.length, passed = right >= Study.examPass;
    return Scaffold(
      backgroundColor: Pal.paper,
      appBar: bar('نتيجة الامتحان'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 26, 16, 26), children: [
        Center(child: Stamp(passed ? 'نجحت' : 'ليس بعد', day: '$right / ${questions.length}', color: passed ? Pal.green : Pal.red, size: 172, round: true)),
        const SizedBox(height: 22),
        Text(
          passed ? 'للنجاح في امتحان الجنسية تحتاج 17 إجابة صحيحة، وعندك $right.' : 'تحتاج 17 إجابة صحيحة، وعندك $right. راجع أخطاءك وجرب مرة أخرى.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, height: 1.6, fontWeight: FontWeight.w700, color: Pal.ink),
        ),
        const SizedBox(height: 6),
        const Text('في اختبار «الحياة في ألمانيا» في نهاية دورة الاندماج تكفي 15 إجابة.', textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.6, color: Pal.soft)),
        const SizedBox(height: 20),
        if (wrong.isNotEmpty)
          FilledButton(
            key: const Key('repeat'),
            style: filled(),
            onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => PracticeScreen(study: study, voice: voice, title: 'أخطاء الامتحان', questions: [for (final (q, _) in wrong) q]))),
            child: Text(wrong.length == 1 ? 'تدرّب على الخطأ' : 'تدرّب على أخطائك (${wrong.length})'),
          ),
        const SizedBox(height: 10),
        OutlinedButton(key: const Key('finish'), style: outlined(), onPressed: () => Navigator.pop(context), child: const Text('رجوع')),
        if (wrong.isNotEmpty) ...[
          const SizedBox(height: 24),
          const Text('ما أخطأت فيه', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Pal.ink)),
          const SizedBox(height: 10),
          for (final (q, a) in wrong)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Sheet(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Foreign(q.text, style: const TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w700, color: Pal.ink)),
                  Text(q.arabic, style: const TextStyle(fontSize: 15, height: 1.6, fontWeight: FontWeight.w600, color: Pal.arabic)),
                  const SizedBox(height: 8),
                  _mark(Icons.check_rounded, q.answers[q.right], Pal.green, FontWeight.w700),
                  if (q.arabicAnswers[q.right] != q.answers[q.right]) Text(q.arabicAnswers[q.right], style: const TextStyle(fontSize: 14.5, height: 1.6, color: Pal.green)),
                  const SizedBox(height: 4),
                  a == null
                      ? const Text('لم تجب عن هذا السؤال', style: TextStyle(fontSize: 14.5, height: 1.6, color: Pal.red))
                      : _mark(Icons.close_rounded, q.answers[a], Pal.red, FontWeight.w500),
                ]),
              ),
            ),
        ],
      ]),
    );
  }

  Widget _mark(IconData icon, String text, Color color, FontWeight weight) => Row(textDirection: TextDirection.ltr, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 2, right: 6), child: Icon(icon, size: 20, color: color)),
        Expanded(child: Foreign(text, style: TextStyle(fontSize: 15.5, height: 1.5, fontWeight: weight, color: color))),
      ]);
}
