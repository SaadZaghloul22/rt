import 'dart:math';

import 'package:flutter/material.dart';

import 'backdrop.dart';

/// The words to find, one row of boxes per word, longest at the bottom.
class Board extends StatelessWidget {
  final List<String> words;
  final bool Function(String) isFound;
  final Set<int> Function(String) revealed;
  final String? flash;
  const Board({super.key, required this.words, required this.isFound, required this.revealed, this.flash});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final cols = words.length > 5 ? 2 : 1;
        final rows = (words.length / cols).ceil();
        final maxLen = words.map((w) => w.length).reduce(max);
        const gap = 5.0;
        const colGap = 18.0;
        final colWidth = (c.maxWidth - colGap * (cols - 1)) / cols;
        final box = [((colWidth - gap * (maxLen - 1)) / maxLen), ((c.maxHeight - 8 * (rows - 1)) / rows) - 2, 46.0].reduce(min).clamp(18.0, 46.0).toDouble();
        final columns = <List<String>>[for (var k = 0; k < cols; k++) words.skip(k * rows).take(rows).toList()];
        return Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (var k = 0; k < cols; k++) ...[
                if (k > 0) const SizedBox(width: colGap),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    for (final w in columns[k])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: AnimatedScale(
                          scale: flash == w ? 1.1 : 1,
                          duration: const Duration(milliseconds: 180),
                          child: _WordRow(word: w, box: box, gap: gap, found: isFound(w), shown: revealed(w)),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      });
}

class _WordRow extends StatelessWidget {
  final String word;
  final double box;
  final double gap;
  final bool found;
  final Set<int> shown;
  const _WordRow({required this.word, required this.box, required this.gap, required this.found, required this.shown});

  @override
  Widget build(BuildContext context) => Row(
        key: Key('word-$word'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < word.length; i++) ...[
            if (i > 0) SizedBox(width: gap),
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: box,
              height: box,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: found ? Palette.cream : (shown.contains(i) ? Palette.cream.withValues(alpha: .85) : Colors.white.withValues(alpha: .22)),
                borderRadius: BorderRadius.circular(box * .22),
                border: Border.all(color: Colors.white.withValues(alpha: found ? 0 : .35)),
              ),
              child: found || shown.contains(i)
                  ? Text(
                      word[i],
                      style: TextStyle(
                        fontSize: box * .58,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: found ? Palette.ink : Palette.goldDeep,
                      ),
                    )
                  : null,
            ),
          ],
        ],
      );
}
