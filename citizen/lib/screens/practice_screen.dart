import 'package:flutter/material.dart';

import '../ads/ads.dart';
import '../data/bank.dart';
import '../data/study.dart';
import '../services/store_prompts.dart';
import '../services/voice.dart';
import 'common.dart';
import 'question_card.dart';

/// Goes through a list of questions; the answer is explained at once.
class PracticeScreen extends StatefulWidget {
  final Study study;
  final Voice voice;
  final String title;
  final List<Question> questions;
  const PracticeScreen({super.key, required this.study, required this.voice, required this.title, required this.questions});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  final _scroll = ScrollController();
  int _at = 0, _right = 0;
  int? _chosen;

  bool get _done => _at >= widget.questions.length;

  @override
  void dispose() {
    widget.voice.stop();
    _scroll.dispose();
    super.dispose();
  }

  void _choose(int i) {
    if (_chosen != null) return;
    final q = widget.questions[_at];
    setState(() {
      _chosen = i;
      if (i == q.right) _right++;
    });
    widget.study.answered(q.id, i == q.right);
  }

  void _next() {
    widget.voice.stop();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _at++;
      _chosen = null;
    });
    if (_done) {
      StorePrompts.success();
      Ads.onBreak();
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.questions.length;
    if (_done) return _end(context, n);
    final q = widget.questions[_at], study = widget.study, open = _chosen != null;
    return Scaffold(
      backgroundColor: Pal.paper,
      appBar: bar(widget.title, bottom: RoundLine((_at + (open ? 1 : 0)) / n), actions: [
        Center(child: Padding(padding: const EdgeInsetsDirectional.only(end: 16), child: Text('${_at + 1} / $n', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Pal.gold)))),
      ]),
      body: ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(14, 14, 14, 20), children: [
        QuestionCard(question: q, voice: widget.voice, arabic: study.arabic, chosen: _chosen, open: open, onChoose: open ? null : _choose),
        if (open && q.why.isNotEmpty)
          Sheet(
            color: Pal.goldBack,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.lightbulb_rounded, color: Color(0xFFA97B16)),
              const SizedBox(width: 10),
              Expanded(child: Text(q.why, style: const TextStyle(fontSize: 16, height: 1.6, fontWeight: FontWeight.w600, color: Pal.ink))),
            ]),
          ),
      ]),
      bottomNavigationBar: Foot(
        child: open
            ? FilledButton(
                key: const Key('next'),
                style: filled(_chosen == q.right ? Pal.green : Pal.navy),
                onPressed: _next,
                child: Text(_at + 1 == n ? 'النتيجة' : _chosen == q.right ? 'صحيح! التالي' : 'التالي'),
              )
            : SwitchListTile(
                key: const Key('arabic'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                activeTrackColor: Pal.arabic,
                title: const Text('الترجمة العربية', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Pal.ink)),
                subtitle: const Text('أطفئها عندما تقوى لغتك، فالامتحان بالألمانية', style: TextStyle(fontSize: 13)),
                value: study.arabic,
                onChanged: (v) => setState(() => study.choose(arabic: v)),
              ),
      ),
    );
  }

  Widget _end(BuildContext context, int n) => Scaffold(
        backgroundColor: Pal.paper,
        appBar: bar(widget.title),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stamp('$_right / $n', day: widget.study.today, color: _right * 2 >= n ? Pal.green : Pal.red, size: 170, round: true),
              const SizedBox(height: 26),
              Text(
                _right == n ? 'كلها صحيحة. ممتاز!' : 'الأسئلة التي أخطأت فيها محفوظة في «أخطائي» حتى تجيب عنها صح.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17.5, height: 1.6, fontWeight: FontWeight.w700, color: Pal.ink),
              ),
              const SizedBox(height: 26),
              FilledButton(key: const Key('finish'), style: filled(), onPressed: () => Navigator.pop(context), child: const Text('رجوع')),
            ]),
          ),
        ),
      );
}
