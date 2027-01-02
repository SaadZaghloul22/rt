import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../ear/match.dart';
import '../quran/quran.dart';

String arabicDigits(int n) => '$n'.replaceAllMapped(RegExp(r'\d'), (m) => String.fromCharCode(0x0660 + int.parse(m[0]!)));

/// The parts a passage is drawn in, (from, to) in words. A long one is cut at ends of verses, so only the parts near the screen are made.
List<(int, int)> partsOf(RangeText t) {
  if (t.length <= 500) return [(0, t.length)];
  final out = <(int, int)>[];
  var a = 0;
  for (var i = 0; i < t.length; i++) {
    if (i + 1 - a < 70 && i + 1 < t.length || !t.closes(i)) continue;
    out.add((a, i + 1));
    a = i + 1;
  }
  return out;
}

/// The verses, word by word. Hidden words are bars of the word's own width until they are said.
/// A long passage has hundreds of words: what the screen holds is there at once, the rest follows a few words at a time.
class PassageView extends StatefulWidget {
  const PassageView({super.key, required this.text, required this.marks, required this.size, this.hidden = false, this.pale = false, this.helped = const {}, this.mended = const {}, this.cover, this.from = 0, this.to, this.keys, this.onTap});
  final RangeText text;
  final List<ValueListenable<Mark>> marks;
  final double size;
  final bool hidden;
  final bool pale; // the verses are open: what he has not said yet is lighter, so he sees where he is
  final Set<int> helped;
  final Set<int> mended; // said right only after he was told
  final bool Function(int i)? cover; // which words are hidden, when it is neither all nor none
  final int from;
  final int? to; // only these words of the passage
  final List<GlobalKey>? keys;
  final void Function(int i)? onTap;

  @override
  State<PassageView> createState() => _PassageViewState();
}

class _PassageViewState extends State<PassageView> {
  static const _more = 24; // words added in one frame
  final _made = <int, (bool, bool, Widget)>{}; // each word as it was made, so a change of one word does not make them all again
  final _ends = <int, Widget>{};
  int _shown = 0;
  bool _growing = false;
  TextStyle? _style, _soft;

  bool _covered(int i) => widget.cover?.call(i) ?? (widget.hidden && !widget.helped.contains(i));

  @override
  void didUpdateWidget(PassageView old) {
    super.didUpdateWidget(old);
    final w = widget, other = old.text != w.text || old.from != w.from;
    if (other) _shown = 0;
    if (other || old.to != w.to || old.marks != w.marks || old.keys != w.keys || old.pale != w.pale || (old.onTap == null) != (w.onTap == null)) _forget();
  }

  void _forget() {
    _made.clear();
    _ends.clear();
  }

  /// About as many words as fill the screen.
  int _screenful() {
    final s = MediaQuery.sizeOf(context);
    return math.max(40, s.height * math.min(s.width, 680) / (4.7 * widget.size * widget.size)).ceil();
  }

  Widget _word(int i) {
    final covered = _covered(i), mended = widget.mended.contains(i), made = _made[i];
    if (made != null && made.$1 == covered && made.$2 == mended) return made.$3;
    final marks = widget.marks[i], first = marks.value, shown = widget.text.spots[i].word.shown, style = _style!, soft = _soft!, pale = widget.pale, tap = widget.onTap != null;
    final w = ValueListenableBuilder<Mark>(
      key: widget.keys?[i],
      valueListenable: marks,
      builder: (context, m, _) => _Word(
        key: ValueKey('w$i'),
        text: shown,
        mark: m,
        hidden: m == Mark.none && _covered(i),
        mended: widget.mended.contains(i),
        comes: m != first,
        style: pale && m == Mark.none ? soft : style,
        onTap: tap ? () => widget.onTap?.call(i) : null,
      ),
    );
    _made[i] = (covered, mended, w);
    return w;
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, text = widget.text, from = widget.from, end = widget.to ?? text.length;
    final style = TextStyle(fontFamily: quranFont, fontSize: widget.size, height: 2.05, color: c.onSurface), soft = style.copyWith(color: c.onSurfaceVariant);
    if (style != _style || soft != _soft) {
      _forget();
      _style = style;
      _soft = soft;
    }
    if (_shown == 0) _shown = _screenful();
    final now = math.min(end, from + _shown);
    final children = <Widget>[
      for (var i = from; i < now; i++) ...[
        _word(i),
        if (text.closes(i)) _ends[i] ??= Text('\u06DD${arabicDigits(text.spots[i].ayah)}', style: soft.copyWith(fontSize: widget.size * .86)),
      ],
    ];
    if (now < end && !_growing) {
      _growing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _growing = false;
        if (mounted) setState(() => _shown += _more);
      });
    }
    final top = text.range.from == 1 && from == 0 ? text.sura.basmala : null;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(children: [
        if (top != null) Text(top, textAlign: TextAlign.center, style: soft.copyWith(fontSize: widget.size * .9)),
        Wrap(alignment: WrapAlignment.center, spacing: widget.size * .2, children: children),
      ]),
    );
  }
}

/// A verse of the sura outside the passage he recites: only to read.
class RestVerse extends StatelessWidget {
  const RestVerse({super.key, required this.sura, required this.ayah, required this.size, this.strong = false});
  final bool strong; // the verse he is looking for
  final Sura sura;
  final int ayah;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, soft = c.onSurfaceVariant;
    final style = TextStyle(fontFamily: quranFont, fontSize: size * .9, height: 2.05, color: soft);
    return SizedBox(
      width: double.infinity,
      child: Column(children: [
        if (ayah == 1 && sura.basmala != null) Text(sura.basmala!, textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: style),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: strong ? BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(16)) : null,
          child: Text('${[for (final w in sura.words(ayah)) w.shown].join(' ')} \u06DD${arabicDigits(ayah)}', textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: strong ? style.copyWith(color: c.onPrimaryContainer) : style),
        ),
      ]),
    );
  }
}

class _Word extends StatelessWidget {
  const _Word({super.key, required this.text, required this.mark, required this.hidden, required this.style, this.mended = false, this.comes = false, this.onTap});
  final String text;
  final Mark mark;
  final bool hidden, mended;
  final bool comes; // the mark has just been given: its ground comes softly
  final TextStyle style;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tones = Tones.of(context);
    final (ink, paper) = tones.word(mended && mark.good ? Mark.near : mark);
    final word = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(text, softWrap: false, style: hidden ? style.copyWith(color: Colors.transparent) : ink == null ? style : style.copyWith(color: ink)),
    );
    if (hidden) {
      return ExcludeSemantics(child: CustomPaint(painter: _Bar(tones.hidden), child: word));
    }
    // only a slip has a coloured ground
    final box = paper == null
        ? word
        : TweenAnimationBuilder<double>(
            tween: Tween(begin: comes ? 0 : 1, end: 1),
            duration: const Duration(milliseconds: 220),
            builder: (_, v, child) => DecoratedBox(decoration: BoxDecoration(color: paper.withValues(alpha: paper.a * v), borderRadius: BorderRadius.circular(10)), child: child),
            child: word,
          );
    return onTap == null ? box : GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: box);
  }
}

class _Bar extends CustomPainter {
  const _Bar(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height * .3;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(1, size.height * .38, size.width - 2, h), Radius.circular(h * .3)), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Bar old) => old.color != color;
}
