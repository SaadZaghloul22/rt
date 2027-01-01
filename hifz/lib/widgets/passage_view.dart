import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../ear/match.dart';
import '../quran/quran.dart';

String arabicDigits(int n) => '$n'.replaceAllMapped(RegExp(r'\d'), (m) => String.fromCharCode(0x0660 + int.parse(m[0]!)));

/// The verses, word by word. Hidden words are bars of the word's own width until they are said.
class PassageView extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final soft = Theme.of(context).colorScheme.onSurfaceVariant;
    final style = TextStyle(fontFamily: quranFont, fontSize: size, height: 2.05, color: Theme.of(context).colorScheme.onSurface);
    final children = <Widget>[];
    for (var i = from; i < (to ?? text.length); i++) {
      final s = text.spots[i];
      children.add(ValueListenableBuilder<Mark>(
        key: keys?[i],
        valueListenable: marks[i],
        builder: (context, m, _) => _Word(
          key: ValueKey('w$i'),
          text: s.word.shown,
          mark: m,
          hidden: m == Mark.none && (cover?.call(i) ?? (hidden && !helped.contains(i))),
          mended: mended.contains(i),
          style: pale && m == Mark.none ? style.copyWith(color: soft) : style,
          onTap: onTap == null ? null : () => onTap!(i),
        ),
      ));
      if (text.closes(i)) {
        children.add(Text('\u06DD${arabicDigits(s.ayah)}', style: style.copyWith(color: soft, fontSize: size * .86)));
      }
    }
    final top = text.range.from == 1 && from == 0 ? text.sura.basmala : null;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(children: [
        if (top != null) Text(top, textAlign: TextAlign.center, style: style.copyWith(color: soft, fontSize: size * .9)),
        Wrap(alignment: WrapAlignment.center, spacing: size * .2, children: children),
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
  const _Word({super.key, required this.text, required this.mark, required this.hidden, required this.style, this.mended = false, this.onTap});
  final String text;
  final Mark mark;
  final bool hidden, mended;
  final TextStyle style;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tones = Tones.of(context);
    final (ink, paper) = tones.word(mended && mark.good ? Mark.near : mark);
    final word = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(text, softWrap: false, style: style.copyWith(color: hidden ? Colors.transparent : ink)),
    );
    if (hidden) {
      return ExcludeSemantics(child: CustomPaint(painter: _Bar(tones.hidden), child: word));
    }
    final box = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(color: paper ?? Colors.transparent, borderRadius: BorderRadius.circular(10)),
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
