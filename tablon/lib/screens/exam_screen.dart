import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/say.dart';
import '../ads/ads.dart';
import '../data/exam.dart';
import '../kit/kit.dart';
import '../services/store_prompts.dart';
import '../widgets/lamp_icon.dart';

class ExamScreen extends StatefulWidget {
  final SharedPreferences prefs;
  final Random? random;
  const ExamScreen({super.key, required this.prefs, this.random});

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  static const _ok = Color(0xFF36C978);
  static const _bad = Color(0xFFFF6B5E);
  List<ExamQuestion>? _exam;
  int _index = 0;
  int _score = 0;
  String? _picked;

  void _begin() => setState(() {
        _exam = makeExam(widget.random ?? Random());
        _index = 0;
        _score = 0;
        _picked = null;
      });

  void _pick(String o) {
    if (_picked != null) return;
    final right = o == _exam![_index].answer;
    right ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();
    setState(() {
      _picked = o;
      if (right) _score++;
    });
  }

  Future<void> _next() async {
    setState(() {
      _index++;
      _picked = null;
    });
    if (_index < _exam!.length) return;
    if (_score > (widget.prefs.getInt('best') ?? -1)) await widget.prefs.setInt('best', _score);
    if (_score >= 7) await StorePrompts.success();
  }

  @override
  Widget build(BuildContext context) {
    final exam = _exam;
    return SafeArea(
      bottom: false,
      child: exam == null
          ? _intro()
          : _index >= exam.length
              ? _result(exam.length)
              : _question(exam[_index], exam.length),
    );
  }

  Widget _intro() {
    final best = widget.prefs.getInt('best');
    return ListView(padding: const EdgeInsets.fromLTRB(22, 30, 22, 20), children: [
      const Icon(Icons.car_repair_rounded, size: 92, color: Color(0xFFFFB020)),
      const SizedBox(height: 14),
      Text(say('لمبة نوّرت وإنت ماشي... تعرف تتصرف؟', 'أضاءت لمبة وأنت تقود... هل تعرف كيف تتصرف؟'),
          textAlign: TextAlign.center, style: TextStyle(fontSize: 25, height: 1.45, fontWeight: FontWeight.w800, color: Tones.text)),
      const SizedBox(height: 10),
      Text(say('10 أسئلة: تعرف اللمبة، وتقرر تقف ولا تكمّل. بعد كل سؤال هتعرف الصح وليه.', '10 أسئلة: تعرف اللمبة وتقرر هل تقف أم تكمل. بعد كل سؤال تعرف الصحيح ولماذا.'),
          textAlign: TextAlign.center, style: TextStyle(fontSize: 16.5, height: 1.6, color: Tones.soft)),
      if (best != null)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text(say('أحسن نتيجة ليك: $best من 10', 'أفضل نتيجة لك: $best من 10'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: _ok)),
        ),
      const SizedBox(height: 26),
      FilledButton(key: const Key('begin'), onPressed: _begin, child: Text(say('ابدأ الامتحان', 'ابدأ الاختبار'))),
      const RateCard(),
    ]);
  }

  Widget _question(ExamQuestion q, int total) => Column(children: [
        LinearProgressIndicator(value: (_index + 1) / total, minHeight: 5, color: const Color(0xFFFFB020), backgroundColor: Tones.raised),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 14), children: [
            Row(children: [
              Text('سؤال ${_index + 1} من $total', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Tones.soft)),
              const Spacer(),
              Text(say('صح: $_score', 'صحيح: $_score'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _ok)),
            ]),
            const SizedBox(height: 12),
            Container(
              height: 168,
              decoration: BoxDecoration(color: Tones.panel, borderRadius: BorderRadius.circular(26), border: Border.all(color: Tones.line)),
              child: Center(child: LampIcon(q.lamp, size: 100, glow: true, key: Key('exam-${q.lamp.id}'))),
            ),
            const SizedBox(height: 14),
            Text(q.prompt, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: Tones.text)),
            if (q.askAction) Text(q.lamp.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Tones.soft)),
            const SizedBox(height: 12),
            for (final (i, o) in q.options.indexed) Padding(padding: const EdgeInsets.only(bottom: 10), child: _option(q, i, o)),
            if (_picked != null)
              Container(
                key: const Key('why'),
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Tones.raised, borderRadius: BorderRadius.circular(16)),
                child: Text('${q.lamp.meaning} ${q.lamp.action}', style: const TextStyle(fontSize: 16, height: 1.6, color: Tones.text)),
              ),
          ]),
        ),
        if (_picked != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(key: const Key('next'), onPressed: _next, child: Text(_index == total - 1 ? say('شوف النتيجة', 'عرض النتيجة') : say('اللي بعده', 'التالي'))),
            ),
          ),
      ]);

  Widget _option(ExamQuestion q, int i, String o) {
    final done = _picked != null;
    final color = !done
        ? null
        : o == q.answer
            ? _ok
            : o == _picked
                ? _bad
                : null;
    return Material(
      color: Tones.raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: color ?? Colors.transparent, width: 2.5)),
      child: InkWell(
        key: Key('opt-$i'),
        borderRadius: BorderRadius.circular(14),
        onTap: done ? null : () => _pick(o),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            Expanded(
              child: Text(o, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: color ?? (done ? Tones.soft : Tones.text))),
            ),
            if (color != null) Icon(color == _ok ? Icons.check_circle_rounded : Icons.cancel_rounded, color: color),
          ]),
        ),
      ),
    );
  }

  Widget _result(int total) {
    final text = switch (_score) {
      >= 9 => say('أسطى! الميكانيكي هيسألك إنت.', 'خبير! الميكانيكي سيسألك أنت.'),
      >= 7 => say('كويس جدًا، عربيتك في إيد أمينة.', 'ممتاز، سيارتك في يد أمينة.'),
      >= 5 => say('ماشي الحال، بس راجع اللمبات الحمرا.', 'لا بأس، لكن راجع اللمبات الحمراء.'),
      _ => say('ادخل على «اللمبات» وارجع تاني، دي ممكن تنقذ الموتور.', 'راجع صفحة «اللمبات» ثم أعد الاختبار، فقد تنقذ محرك سيارتك.'),
    };
    return ListView(padding: const EdgeInsets.fromLTRB(22, 40, 22, 20), children: [
      Text('$_score من $total',
          key: const Key('score'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 64, height: 1.2, fontWeight: FontWeight.w800, color: _score >= 7 ? _ok : const Color(0xFFFFB020))),
      const SizedBox(height: 8),
      Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, height: 1.5, fontWeight: FontWeight.w700, color: Tones.text)),
      const SizedBox(height: 28),
      FilledButton(
        key: const Key('again'),
        onPressed: () {
          Ads.onBreak();
          _begin();
        },
        child: Text(say('امتحان جديد', 'اختبار جديد')),
      ),
      const RateCard(),
    ]);
  }
}
