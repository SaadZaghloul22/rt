import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme.dart';
import '../data/dictionary.dart';
import '../l10n/strings.dart';
import '../screens/entry_screen.dart';
import '../screens/settings_screen.dart';
import '../services/interpreter.dart';
import '../services/store_prompts.dart';
import 'common.dart';

/// The symbols found in the books, as tappable chips.
class FoundSymbols extends StatelessWidget {
  final List<Entry> symbols;
  const FoundSymbols({super.key, required this.symbols});

  @override
  Widget build(BuildContext context) {
    if (symbols.isEmpty) return NoteBox(context.t('no_symbols'), icon: Icons.menu_book_outlined);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(context.t('found_symbols'), style: const TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Directionality(
        textDirection: TextDirection.rtl,
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in symbols)
            ActionChip(
              avatar: Icon(Icons.menu_book_rounded, size: 16, color: e.source == Source.nabulsi ? AppColors.gold : AppColors.calm),
              label: Text(e.term),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EntryScreen(entry: e))),
            ),
        ]),
      ),
    ]);
  }
}

/// Offline / failed fallback: the matching passages straight from the books.
class BookPassages extends StatelessWidget {
  final List<Entry> symbols;
  final String dream;
  const BookPassages({super.key, required this.symbols, required this.dream});

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final e in symbols)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EntryScreen(entry: e))),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(e.term, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                        SourceBadge(e.source),
                      ]),
                      const SizedBox(height: 6),
                      Text(DreamDictionary.excerpt(e, dream, maxChars: 420), style: const TextStyle(height: 1.8)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]);
}

/// The AI reading, laid out in sections, with share.
class ReadingCard extends StatelessWidget {
  final DreamReading reading;
  final String dream;
  const ReadingCard({super.key, required this.reading, required this.dream});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget block(String title, String body, IconData icon) => Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 18, color: AppColors.gold),
              const SizedBox(width: 6),
              Flexible(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))),
            ]),
            const SizedBox(height: 4),
            SelectableText(body, style: const TextStyle(height: 1.75)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        key: const Key('reading-card'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.auto_awesome, color: AppColors.gold),
              const SizedBox(width: 8),
              Expanded(child: Text(context.t('reading'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
              IconButton(
                tooltip: context.t('share'),
                icon: const Icon(Icons.share_rounded),
                onPressed: () async {
                  final body = reading.asText(
                    symbolsTitle: context.tr('symbols_title'),
                    traditionalTitle: context.tr('traditional_title'),
                    reflectionTitle: context.tr('reflection_title'),
                  );
                  await SharePlus.instance.share(ShareParams(text: '$body\n\n${context.tr('share_footer')}'));
                  StorePrompts.maybeAskReview();
                },
              ),
            ]),
            if (reading.summary.isNotEmpty) ...[
              const SizedBox(height: 6),
              SelectableText(reading.summary, style: const TextStyle(fontSize: 15.5, height: 1.8, fontWeight: FontWeight.w600)),
            ],
            if (reading.symbols.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(context.t('symbols_title'), style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              for (final s in reading.symbols)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: scheme.surfaceContainer, borderRadius: BorderRadius.circular(14)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.symbol, style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(s.meaning, style: const TextStyle(height: 1.65)),
                  ]),
                ),
            ],
            if (reading.traditional.isNotEmpty) block(context.t('traditional_title'), reading.traditional, Icons.menu_book_rounded),
            if (reading.reflection.isNotEmpty) block(context.t('reflection_title'), reading.reflection, Icons.self_improvement),
            if (reading.advice.isNotEmpty) ...[
              const SizedBox(height: 14),
              NoteBox(reading.advice, icon: Icons.favorite_border, color: AppColors.calm),
            ],
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                key: const Key('report-btn'),
                onPressed: () => reportAi(
                  context,
                  '$dream\n\n${reading.asText(symbolsTitle: '', traditionalTitle: '', reflectionTitle: '')}',
                ),
                icon: const Icon(Icons.flag_outlined, size: 18),
                label: Text(context.t('report')),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      AdabCard(good: !reading.disturbing),
      const SizedBox(height: 12),
      NoteBox(context.t('disclaimer'), icon: Icons.balance_outlined, color: AppColors.warn),
    ]);
  }
}

/// Resolves stored symbol refs to entries (skipping any no longer in the data).
List<Entry> resolveRefs(BuildContext context, List<String> refs) {
  final d = context.read<DictionaryStore>().dict;
  if (d == null) return const [];
  return [for (final r in refs) ?d.byRef(r)];
}
