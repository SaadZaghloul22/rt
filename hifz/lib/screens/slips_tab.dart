import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../quran/quran.dart';
import '../state/app_state.dart';
import '../state/memory.dart';
import '../widgets/common.dart';
import 'start.dart';

class SlipsTab extends StatelessWidget {
  const SlipsTab({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), t = Theme.of(context), all = app.memory.weak();
    if (all.isEmpty) {
      return Measure(
        child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          EmptyNote(icon: Icons.spellcheck_rounded, title: context.t('slips_empty'), body: context.t('slips_empty_body')),
        ]),
      );
    }
    return Measure(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: all.length + 1,
        separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 12 : 10),
        itemBuilder: (_, i) => i == 0 ? Text(context.t('slips_top'), style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)) : _Slip(all[i - 1]),
      ),
    );
  }
}

class _Slip extends StatelessWidget {
  const _Slip(this.at);
  final SlipAt at;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), t = Theme.of(context), tones = Tones.of(context);
    final words = app.quran.sura(at.s).words(at.ayah), i = at.index.clamp(0, words.length - 1);
    final a = i > 2 ? i - 2 : 0, b = i + 3 < words.length ? i + 3 : words.length;
    final style = TextStyle(fontFamily: quranFont, fontSize: 24, height: 2, color: t.colorScheme.onSurface);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => startRecital(context, Range(at.s, at.ayah, at.ayah)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text.rich(
              TextSpan(children: [
                if (a > 0) const TextSpan(text: '… '),
                for (var k = a; k < b; k++) ...[
                  TextSpan(text: words[k].plain, style: k == i ? TextStyle(color: tones.bad, backgroundColor: tones.badBg) : null),
                  if (k + 1 < b) const TextSpan(text: ' '),
                ],
                if (b < words.length) const TextSpan(text: ' …'),
              ]),
              textDirection: TextDirection.rtl,
              style: style,
            ),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: Text(app.rangeText(Range(at.s, at.ayah, at.ayah)), style: t.textTheme.bodySmall)),
              Text(context.t('times', {'n': at.slip.times}), style: t.textTheme.bodySmall),
            ]),
          ]),
        ),
      ),
    );
  }
}
