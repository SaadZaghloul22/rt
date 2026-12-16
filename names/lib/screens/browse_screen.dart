import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/arabic.dart';
import '../core/theme.dart';
import '../data/names.dart';
import '../l10n/strings.dart';
import '../widgets/common.dart';
import 'name_screen.dart';

/// Names by first letter, for boys, girls or both, optionally Quranic only.
class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key});

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  String _gender = '';
  bool _quran = false;
  bool _intl = false;

  @override
  Widget build(BuildContext context) {
    final db = context.watch<NamesStore>().db;
    if (db == null) return const Padding(padding: EdgeInsets.all(16), child: SkeletonList());
    final pool = db.filter(gender: _gender, quranOnly: _quran, intlOnly: _intl);
    final counts = <String, int>{};
    for (final n in pool) {
      final l = Ar.letter(n.ar);
      counts[l] = (counts[l] ?? 0) + 1;
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        GenderFilter(value: _gender, onChanged: (g) => setState(() => _gender = g)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilterChip(
            key: const Key('quran-filter'),
            avatar: const Icon(Icons.menu_book_rounded, size: 16),
            label: Text(context.t('quran_only')),
            selected: _quran,
            onSelected: (v) => setState(() {
              _quran = v;
              if (v) _intl = false;
            }),
          ),
          FilterChip(
            key: const Key('intl-filter'),
            avatar: const Icon(Icons.public_rounded, size: 16),
            label: Text(context.t('intl_only')),
            selected: _intl,
            onSelected: (v) => setState(() {
              _intl = v;
              if (v) _quran = false;
            }),
          ),
        ]),
        const SizedBox(height: 8),
        Text(context.t('names_n', {'n': '${pool.length}'}), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: [
            for (final l in Ar.alphabet)
              if ((counts[l] ?? 0) > 0)
                Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => LetterScreen(letter: l, gender: _gender, quranOnly: _quran, intlOnly: _intl))),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(l, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.calm)),
                      Text('${counts[l]}', style: const TextStyle(fontSize: 11)),
                    ]),
                  ),
                ),
          ],
        ),
      ],
    );
  }
}

class GenderFilter extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const GenderFilter({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => SegmentedButton<String>(
        key: const Key('gender-filter'),
        segments: [
          ButtonSegment(value: '', label: Text(context.t('all'))),
          ButtonSegment(value: 'm', label: Text(context.t('boys')), icon: const Icon(Icons.boy_rounded)),
          ButtonSegment(value: 'f', label: Text(context.t('girls')), icon: const Icon(Icons.girl_rounded)),
        ],
        selected: {value},
        onSelectionChanged: (s) => onChanged(s.first),
      );
}

class LetterScreen extends StatelessWidget {
  final String letter;
  final String gender;
  final bool quranOnly;
  final bool intlOnly;
  const LetterScreen({super.key, required this.letter, this.gender = '', this.quranOnly = false, this.intlOnly = false});

  @override
  Widget build(BuildContext context) {
    final list = context.watch<NamesStore>().db!.filter(letter: letter, gender: gender, quranOnly: quranOnly, intlOnly: intlOnly);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('letter_title', {'l': letter}))),
      body: list.isEmpty
          ? EmptyState(icon: Icons.search_off, text: context.t('no_names'))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => NameTile(
                name: list[i],
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NameScreen(name: list[i]))),
              ),
            ),
    );
  }
}
