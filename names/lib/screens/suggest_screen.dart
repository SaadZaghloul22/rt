import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/arabic.dart';
import '../core/theme.dart';
import '../data/name_lists.dart';
import '../data/names.dart';
import '../l10n/strings.dart';
import '../widgets/common.dart';
import 'browse_screen.dart';
import 'match_screen.dart';
import 'name_screen.dart';

/// Pick boy/girl and a first letter; get five random names to consider.
class SuggestScreen extends StatefulWidget {
  /// For screenshots and tests: a fixed random seed.
  final int? seed;
  const SuggestScreen({super.key, this.seed});

  @override
  State<SuggestScreen> createState() => _SuggestScreenState();
}

class _SuggestScreenState extends State<SuggestScreen> {
  String _gender = 'f';
  String _letter = '';
  List<NameEntry> _picks = const [];
  late math.Random _rnd = math.Random(widget.seed);

  void _suggest() {
    final db = context.read<NamesStore>().db;
    if (db == null) return;
    final pool = db.filter(gender: _gender, letter: _letter)..shuffle(_rnd);
    setState(() => _picks = pool.take(5).toList());
  }

  @override
  void didUpdateWidget(covariant SuggestScreen old) {
    super.didUpdateWidget(old);
    if (old.seed != widget.seed) _rnd = math.Random(widget.seed);
  }

  @override
  Widget build(BuildContext context) {
    final db = context.watch<NamesStore>().db;
    if (db == null) return const Padding(padding: EdgeInsets.all(16), child: SkeletonList());
    final letters = Ar.alphabet.where((l) => db.filter(letter: l, gender: _gender).isNotEmpty).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Card(
          child: ListTile(
            key: const Key('open-match'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: const Icon(Icons.family_restroom_rounded, color: AppColors.gold, size: 30),
            title: Text(context.t('match_title'), style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(context.t('match_sub'), style: const TextStyle(height: 1.5)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MatchScreen())),
          ),
        ),
        SectionTitle(context.t('lists')),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final l in nameLists)
            ActionChip(
              key: Key('list-${l.id}'),
              label: Text(l.title(Localizations.localeOf(context).languageCode)),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ListScreen(list: l))),
            ),
        ]),
        SectionTitle(context.t('random_title')),
        Text(context.t('suggest_sub'), style: const TextStyle(height: 1.6)),
        const SizedBox(height: 12),
        GenderFilter(
          value: _gender,
          onChanged: (g) => setState(() {
            _gender = g;
            if (_letter.isNotEmpty && db.filter(letter: _letter, gender: g).isEmpty) _letter = '';
            _picks = const [];
          }),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          ChoiceChip(
            label: Text(context.t('any_letter')),
            selected: _letter.isEmpty,
            onSelected: (_) => setState(() => _letter = ''),
          ),
          for (final l in letters)
            ChoiceChip(label: Text(l), selected: _letter == l, onSelected: (_) => setState(() => _letter = l)),
        ]),
        const SizedBox(height: 14),
        FilledButton.icon(
          key: const Key('suggest-btn'),
          onPressed: _suggest,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          icon: Icon(_picks.isEmpty ? Icons.auto_awesome : Icons.refresh),
          label: Text(context.t(_picks.isEmpty ? 'suggest_btn' : 'another'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 14),
        for (final n in _picks)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: NameTile(
              name: n,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NameScreen(name: n))),
            ),
          ),
      ],
    );
  }
}
