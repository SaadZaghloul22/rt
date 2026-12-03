import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/dictionary.dart';
import '../l10n/strings.dart';
import '../widgets/common.dart';
import 'entry_screen.dart';

/// Both books by their own order: al-Nabulsi's letters and Ibn Sirin's chapters.
class BrowseScreen extends StatefulWidget {
  final VoidCallback onInterpret;
  const BrowseScreen({super.key, required this.onInterpret});

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  Source _source = Source.nabulsi;

  @override
  Widget build(BuildContext context) {
    final dict = context.watch<DictionaryStore>().dict;
    if (dict == null) return const Padding(padding: EdgeInsets.all(16), child: SkeletonList());
    final secs = dict.sectionsOf(_source);
    final counts = <int, int>{};
    for (final e in dict.entries) {
      counts[e.section] = (counts[e.section] ?? 0) + 1;
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        SegmentedButton<Source>(
          segments: [
            ButtonSegment(value: Source.nabulsi, label: Text(context.t('letters')), icon: const Icon(Icons.sort_by_alpha)),
            ButtonSegment(value: Source.ibnSirin, label: Text(context.t('chapters')), icon: const Icon(Icons.menu_book)),
          ],
          selected: {_source},
          onSelectionChanged: (s) => setState(() => _source = s.first),
        ),
        const SizedBox(height: 8),
        Text(
          context.t(_source == Source.nabulsi ? 'nabulsi_book' : 'sirin_book'),
          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .6)),
        ),
        const SizedBox(height: 12),
        if (_source == Source.nabulsi)
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1,
            children: [
              for (final s in secs)
                Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _open(s),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(_letter(s.name), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.gold)),
                      Text('${counts[s.id] ?? 0}', style: const TextStyle(fontSize: 11)),
                    ]),
                  ),
                ),
            ],
          )
        else
          for (final s in secs)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  onTap: () => _open(s),
                  title: Text(s.name, textDirection: TextDirection.rtl, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(context.t('entries_n', {'n': '${counts[s.id] ?? 0}'})),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
            ),
      ],
    );
  }

  /// "الألف" → "أ", "الباء" → "ب" …
  static String _letter(String name) {
    const map = {
      'الألف': 'أ', 'الباء': 'ب', 'التاء': 'ت', 'الثاء': 'ث', 'الجيم': 'ج', 'الحاء': 'ح', 'الخاء': 'خ', 'الدال': 'د',
      'الذال': 'ذ', 'الراء': 'ر', 'الزاي': 'ز', 'السين': 'س', 'الشين': 'ش', 'الصاد': 'ص', 'الضاد': 'ض', 'الطاء': 'ط',
      'الظاء': 'ظ', 'العين': 'ع', 'الغين': 'غ', 'الفاء': 'ف', 'القاف': 'ق', 'الكاف': 'ك', 'اللام': 'ل', 'الميم': 'م',
      'النون': 'ن', 'الهاء': 'هـ', 'الواو': 'و', 'الياء': 'ي',
    };
    return map[name.trim()] ?? name;
  }

  void _open(Section s) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => SectionScreen(section: s, onInterpret: widget.onInterpret)));
}

class SectionScreen extends StatelessWidget {
  final Section section;
  final VoidCallback onInterpret;
  const SectionScreen({super.key, required this.section, required this.onInterpret});

  @override
  Widget build(BuildContext context) {
    final dict = context.watch<DictionaryStore>().dict!;
    final list = dict.inSection(section.id);
    return Scaffold(
      appBar: AppBar(title: Text(section.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) => EntryTile(
          entry: list[i],
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => EntryScreen(entry: list[i], onInterpret: onInterpret))),
        ),
      ),
    );
  }
}
