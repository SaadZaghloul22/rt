import 'package:flutter/material.dart';

import '../ads/ads.dart';
import '../data/bank.dart';
import '../data/study.dart';
import '../kit/kit.dart';
import '../services/store_prompts.dart';
import '../services/voice.dart';
import 'common.dart';

const uscisUpdates = 'https://www.uscis.gov/citizenship/find-study-materials-and-resources/check-for-test-updates';

/// The US test is a talk: the officer asks, you answer in your own words. So: hear, say it aloud, look, grade yourself.
class CivicsScreen extends StatefulWidget {
  final Study study;
  final Voice voice;
  final String title;
  final List<Civic> questions;

  /// Counts like the interview and stops when it is decided.
  final bool interview;
  const CivicsScreen({super.key, required this.study, required this.voice, required this.title, required this.questions, this.interview = false});

  @override
  State<CivicsScreen> createState() => _CivicsScreenState();
}

class _CivicsScreenState extends State<CivicsScreen> {
  static const _count = TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Pal.gold);
  final _scroll = ScrollController(), _mine = TextEditingController();
  int _at = 0, _right = 0, _wrong = 0;
  bool _open = false, _over = false;

  Study get study => widget.study;

  @override
  void dispose() {
    widget.voice.stop();
    _scroll.dispose();
    _mine.dispose();
    super.dispose();
  }

  void _grade(bool knew) {
    widget.voice.stop();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    study.answered(widget.questions[_at].id, knew);
    setState(() {
      knew ? _right++ : _wrong++;
      _at++;
      _open = false;
      _over = _at >= widget.questions.length || widget.interview && (_right >= study.interviewPass || _wrong >= study.interviewFail);
    });
    if (!_over) return;
    if (widget.interview) study.finished(false, _right, _right + _wrong);
    if (!widget.interview || _right >= study.interviewPass) StorePrompts.success();
    Ads.onBreak();
  }

  void _show(Civic c) {
    _mine.text = study.own(c);
    setState(() => _open = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_over || widget.questions.isEmpty) return _end(context);
    final c = widget.questions[_at], n = widget.questions.length;
    return Scaffold(
      backgroundColor: Pal.paper,
      appBar: bar(widget.title, bottom: RoundLine((_at + (_open ? 1 : 0)) / n), actions: [
        Center(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: widget.interview
                ? Row(textDirection: TextDirection.ltr, children: [
                    const Icon(Icons.check_rounded, size: 19, color: Pal.gold),
                    Text(' $_right   ', style: _count),
                    const Icon(Icons.close_rounded, size: 19, color: Pal.gold),
                    Text(' $_wrong', style: _count),
                  ])
                : Text('${_at + 1} / $n', textDirection: TextDirection.ltr, style: _count),
          ),
        ),
      ]),
      body: ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(14, 14, 14, 20), children: [
        Sheet(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Text('السؤال ${c.number} من 128', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Pal.soft)),
              if (c.senior) const Padding(padding: EdgeInsetsDirectional.only(start: 6), child: Icon(Icons.star_rounded, size: 18, color: Pal.gold)),
              const Spacer(),
              IconButton(key: const Key('listen'), tooltip: 'استمع', onPressed: () => speak(context, widget.voice, c.text, german: false), icon: const Icon(Icons.volume_up_rounded, color: Pal.arabic)),
            ]),
            Foreign(c.text, style: const TextStyle(fontSize: 21, height: 1.45, fontWeight: FontWeight.w700, color: Pal.ink)),
            if (study.arabic || _open) ...[
              const SizedBox(height: 8),
              Text(c.arabic, style: const TextStyle(fontSize: 17, height: 1.6, fontWeight: FontWeight.w600, color: Pal.arabic)),
            ],
          ]),
        ),
        const SizedBox(height: 14),
        if (_open)
          ..._answers(context, c)
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(widget.interview ? 'أجب بصوت عالٍ بالإنجليزية كأنك أمام الموظف، ثم انظر إلى الإجابة.' : 'قل الإجابة بصوت عالٍ بالإنجليزية أولًا.', style: const TextStyle(fontSize: 15.5, height: 1.6, color: Pal.soft)),
          ),
      ]),
      bottomNavigationBar: Foot(
        child: !_open
            ? FilledButton(key: const Key('show'), style: filled(), onPressed: () => _show(c), child: const Text('أظهر الإجابة'))
            : Row(children: [
                Expanded(child: OutlinedButton(key: const Key('no'), style: outlined(Pal.red), onPressed: () => _grade(false), child: const Text('لم أعرف'))),
                const SizedBox(width: 12),
                Expanded(child: FilledButton(key: const Key('yes'), style: filled(Pal.green), onPressed: () => _grade(true), child: const Text('عرفتها'))),
              ]),
      ),
    );
  }

  List<Widget> _answers(BuildContext context, Civic c) {
    if (c.changing == 'own') return [_ownAnswer(context, c)];
    final others = [for (var i = 0; i < c.answers.length; i++) if (!c.easy.contains(i)) i];
    return [
      Sheet(
        color: Pal.greenBack,
        border: Pal.green,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(c.answers.length == 1 ? 'الإجابة' : c.easy.length == 1 ? 'أسهل إجابة للحفظ' : 'أسهل ${c.easy.length} إجابات للحفظ', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Pal.green)),
          for (final i in c.easy)
            Row(textDirection: TextDirection.ltr, children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Foreign(c.answers[i], style: const TextStyle(fontSize: 19, height: 1.45, fontWeight: FontWeight.w800, color: Pal.ink)),
                    Text(c.arabicAnswers[i], style: const TextStyle(fontSize: 16, height: 1.55, fontWeight: FontWeight.w600, color: Pal.arabic)),
                  ]),
                ),
              ),
              IconButton(tooltip: 'استمع', onPressed: () => speak(context, widget.voice, c.answers[i].replaceAll(RegExp('[()]'), ''), german: false, slow: true), icon: const Icon(Icons.volume_up_rounded, color: Pal.green)),
            ]),
        ]),
      ),
      if (c.changing == 'now') ...[
        const SizedBox(height: 10),
        Sheet(
          color: Pal.goldBack,
          onTap: () => openUrl(uscisUpdates),
          child: const Row(children: [
            Icon(Icons.update_rounded, color: Color(0xFFA97B16)),
            SizedBox(width: 10),
            Expanded(child: Text('هذا الاسم قد يتغير (آخر مراجعة: ديسمبر 2026). اضغط هنا لتتأكد من موقع USCIS قبل المقابلة.', style: TextStyle(fontSize: 14.5, height: 1.6, fontWeight: FontWeight.w600, color: Pal.ink))),
          ]),
        ),
      ],
      if (others.isNotEmpty) ...[
        const SizedBox(height: 14),
        const Text('إجابات أخرى مقبولة', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Pal.soft)),
        const SizedBox(height: 6),
        for (final i in others)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Sheet(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Foreign(c.answers[i], style: const TextStyle(fontSize: 16, height: 1.45, fontWeight: FontWeight.w600, color: Pal.ink)),
                Text(c.arabicAnswers[i], style: const TextStyle(fontSize: 14.5, height: 1.55, color: Pal.arabic)),
              ]),
            ),
          ),
      ],
    ];
  }

  /// Senators, governor, representative and capital depend on the learner's state.
  Widget _ownAnswer(BuildContext context, Civic c) => Sheet(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(c.number == 62 ? 'اختر ولايتك لتظهر العاصمة' : 'الإجابة تختلف حسب ولايتك. ابحث عن الاسم الحالي واكتبه هنا ليبقى محفوظًا.', style: const TextStyle(fontSize: 15.5, height: 1.6, fontWeight: FontWeight.w600, color: Pal.ink)),
          const SizedBox(height: 12),
          if (c.number == 62) ...[
            DropdownButtonFormField<String>(
              key: const Key('usState'),
              initialValue: study.usState,
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              hint: const Text('الولاية'),
              items: [for (final s in capitals.keys) DropdownMenuItem(value: s, child: Text(s))],
              onChanged: (s) => setState(() => study.choose(usState: s)),
            ),
            if (study.usState != null) ...[
              const SizedBox(height: 12),
              Foreign(capitals[study.usState]!, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: Pal.green)),
            ],
          ] else ...[
            TextField(
              key: const Key('own'),
              controller: _mine,
              textDirection: TextDirection.ltr,
              onChanged: (t) => study.setOwn(c, t),
              decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Name', hintTextDirection: TextDirection.ltr),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () => openUrl(switch (c.number) {
                23 => 'https://www.senate.gov/senators/senators-contact.htm',
                29 => 'https://www.house.gov/representatives/find-your-representative',
                _ => 'https://www.usa.gov/state-governor',
              }),
              icon: const Icon(Icons.open_in_new_rounded, size: 19),
              label: const Text('ابحث في الموقع الحكومي الرسمي'),
            ),
          ],
        ]),
      );

  Widget _end(BuildContext context) {
    final all = _right + _wrong, passed = !widget.interview || _right >= study.interviewPass;
    return Scaffold(
      backgroundColor: Pal.paper,
      appBar: bar(widget.title),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(26),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stamp(widget.interview ? (passed ? 'نجحت' : 'ليس بعد') : 'أحسنت', day: '$_right / $all', color: passed ? Pal.green : Pal.red, size: 172, round: true),
            const SizedBox(height: 26),
            Text(
              !widget.interview
                  ? 'عرفت $_right من $all. ما لم تعرفه محفوظ في «للمراجعة».'
                  : passed
                      ? 'الإجابات الصحيحة: ${study.interviewPass}. عند هذا الرقم ينجح المتقدم ويتوقف الموظف عن السؤال.'
                      : 'الإجابات الخاطئة: ${study.interviewFail}. عند هذا الرقم يتوقف الاختبار. راجع البطاقات وجرّب مرة أخرى.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, height: 1.6, fontWeight: FontWeight.w700, color: Pal.ink),
            ),
            const SizedBox(height: 26),
            FilledButton(key: const Key('finish'), style: filled(), onPressed: () => Navigator.pop(context), child: const Text('رجوع')),
          ]),
        ),
      ),
    );
  }
}
