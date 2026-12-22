import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../data/bank.dart';
import '../data/glossary.dart';
import '../services/voice.dart';
import 'common.dart';

/// German text whose exam words can be tapped for their meaning.
class TapWords extends StatefulWidget {
  final String text;
  final TextStyle style;
  final void Function(Word) onWord;
  const TapWords(this.text, {super.key, required this.style, required this.onWord});

  @override
  State<TapWords> createState() => _TapWordsState();
}

class _TapWordsState extends State<TapWords> {
  final _taps = <TapGestureRecognizer>[];

  void _clear() {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final spans = <InlineSpan>[];
    widget.text.splitMapJoin(
      RegExp(r'[A-Za-zÄÖÜäöüß]+'),
      onMatch: (m) {
        final word = lookUp(m[0]!);
        if (word == null) {
          spans.add(TextSpan(text: m[0]));
        } else {
          final tap = TapGestureRecognizer()..onTap = () => widget.onWord(word);
          _taps.add(tap);
          spans.add(TextSpan(
            text: m[0],
            recognizer: tap,
            style: const TextStyle(decoration: TextDecoration.underline, decorationStyle: TextDecorationStyle.dotted, decorationColor: Pal.arabic, decorationThickness: 2),
          ));
        }
        return '';
      },
      onNonMatch: (s) {
        if (s.isNotEmpty) spans.add(TextSpan(text: s));
        return '';
      },
    );
    return Text.rich(TextSpan(children: spans), textDirection: TextDirection.ltr, textAlign: TextAlign.left, style: widget.style);
  }
}

/// A question of the German test with its four answers.
class QuestionCard extends StatefulWidget {
  final Question question;
  final Voice voice;

  /// Show the Arabic under the German.
  final bool arabic;
  final int? chosen;

  /// Show which answer is right.
  final bool open;
  final void Function(int)? onChoose;
  final String? label;
  const QuestionCard({super.key, required this.question, required this.voice, required this.arabic, this.chosen, this.open = false, this.onChoose, this.label});

  @override
  State<QuestionCard> createState() => _QuestionCardState();
}

class _QuestionCardState extends State<QuestionCard> {
  Word? _word;

  @override
  void didUpdateWidget(QuestionCard old) {
    super.didUpdateWidget(old);
    if (old.question.id != widget.question.id) _word = null;
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Sheet(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(widget.label ?? 'السؤال ${q.id} في الكتيب الرسمي', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Pal.soft))),
            IconButton(
              key: const Key('listen'),
              tooltip: 'استمع',
              onPressed: () => speak(context, widget.voice, q.text, german: true),
              icon: const Icon(Icons.volume_up_rounded, color: Pal.arabic),
            ),
          ]),
          TapWords(q.text, onWord: (w) => setState(() => _word = w), style: const TextStyle(fontSize: 19.5, height: 1.5, fontWeight: FontWeight.w700, color: Pal.ink)),
          if (widget.arabic) ...[
            const SizedBox(height: 8),
            Text(q.arabic, style: const TextStyle(fontSize: 17, height: 1.6, fontWeight: FontWeight.w600, color: Pal.arabic)),
          ],
          if (_word case final w?) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('word'),
              padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 4, 4),
              decoration: BoxDecoration(color: Pal.goldBack, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: '\u2068${w.german}\u2069', style: const TextStyle(fontWeight: FontWeight.w800, color: Pal.ink)),
                    TextSpan(text: '  =  ${w.arabic}'),
                  ]), style: const TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w600, color: Pal.arabic)),
                ),
                IconButton(tooltip: 'استمع', onPressed: () => speak(context, widget.voice, w.german, german: true), icon: const Icon(Icons.volume_up_outlined, size: 20, color: Pal.arabic)),
              ]),
            ),
          ],
        ]),
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < 4; i++) Padding(padding: const EdgeInsets.only(bottom: 10), child: _answer(q, i)),
    ]);
  }

  Widget _answer(Question q, int i) {
    final right = widget.open && i == q.right, wrong = widget.open && i == widget.chosen && i != q.right, picked = !widget.open && i == widget.chosen;
    final color = right ? Pal.green : wrong ? Pal.red : picked ? Pal.navy : const Color(0xFF9AA5B5);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: picked || right,
      child: Sheet(
        key: Key('answer-$i'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        color: right ? Pal.greenBack : wrong ? Pal.redBack : Colors.white,
        border: right || wrong || picked ? color : null,
        onTap: widget.onChoose == null ? null : () => widget.onChoose!(i),
        // The box stands on the left, as on the exam paper.
        child: Row(textDirection: TextDirection.ltr, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.only(top: 2, right: 12),
            decoration: BoxDecoration(
              color: right || wrong || picked ? color : Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: color, width: 2),
            ),
            child: right || picked
                ? const Icon(Icons.check_rounded, size: 20, color: Colors.white)
                : wrong
                    ? const Icon(Icons.close_rounded, size: 20, color: Colors.white)
                    : null,
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Foreign(q.answers[i], style: const TextStyle(fontSize: 16.5, height: 1.5, fontWeight: FontWeight.w600, color: Pal.ink)),
              // A year or a number needs no translation.
              if ((widget.arabic || widget.open) && q.arabicAnswers[i] != q.answers[i]) Text(q.arabicAnswers[i], style: const TextStyle(fontSize: 15.5, height: 1.55, fontWeight: FontWeight.w600, color: Pal.arabic)),
            ]),
          ),
        ]),
      ),
    );
  }
}
