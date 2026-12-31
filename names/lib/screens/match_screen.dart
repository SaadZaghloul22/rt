import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/arabic.dart';
import '../core/theme.dart';
import '../data/name_lists.dart';
import '../data/names.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';
import '../widgets/common.dart';
import 'browse_screen.dart';
import 'name_screen.dart';

const _reasonKey = {
  PairReason.rhyme: 'pr_rhyme',
  PairReason.rhythm: 'pr_rhythm',
  PairReason.letter: 'pr_letter',
  PairReason.root: 'pr_root',
};

/// "What goes with Zeyad?": names that share a sibling's rhyme, rhythm, first letter or root.
class MatchScreen extends StatefulWidget {
  final String initial;
  final String gender;
  const MatchScreen({super.key, this.initial = '', this.gender = ''});

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  late final _ctl = TextEditingController(text: widget.initial);
  late String _gender = widget.gender;
  late String _query = widget.initial;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _typed(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = v.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final db = context.watch<NamesStore>().db;
    // A name typed in English is looked up first, so it is matched by its Arabic spelling.
    var query = _query;
    if (db != null && query.isNotEmpty && !Ar.isArabic(query)) {
      final hits = db.search(query, limit: 1);
      if (hits.isNotEmpty && !hits.first.byMeaning) query = hits.first.name.ar;
    }
    final pairs = db == null || query.isEmpty ? const <NamePair>[] : pairsFor(db, query, gender: _gender);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('match_title'))),
      body: ListView(
        key: const Key('match-list'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text(context.t('match_sub'), style: const TextStyle(height: 1.6)),
          const SizedBox(height: 12),
          TextField(
            key: const Key('match-field'),
            controller: _ctl,
            autofocus: widget.initial.isEmpty,
            onChanged: _typed,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            decoration: InputDecoration(hintText: context.t('match_hint'), prefixIcon: const Icon(Icons.family_restroom_rounded)),
          ),
          const SizedBox(height: 12),
          GenderFilter(value: _gender, onChanged: (g) => setState(() => _gender = g)),
          if (query.isNotEmpty) ...[
            SectionTitle(context.t('match_with', {'q': query})),
            if (pairs.isEmpty) NoteBox(context.t('match_none')),
            for (final p in pairs)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
                    child: Text(
                      p.reasons.map((r) => context.t(_reasonKey[r]!)).join('  •  '),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.calm),
                    ),
                  ),
                  NameTile(
                    name: p.name,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NameScreen(name: p.name))),
                  ),
                ]),
              ),
          ],
        ],
      ),
    );
  }
}

/// One ready-made list, for boys, girls or both.
class ListScreen extends StatefulWidget {
  final NameList list;
  final String gender;
  const ListScreen({super.key, required this.list, this.gender = ''});

  @override
  State<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends State<ListScreen> {
  late String _gender = widget.gender;

  @override
  void initState() {
    super.initState();
    StorePrompts.success();
  }

  @override
  Widget build(BuildContext context) {
    final db = context.watch<NamesStore>().db;
    final names = db == null ? const <NameEntry>[] : widget.list.of(db, gender: _gender);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(widget.list.title(lang))),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        itemCount: names.length + 1,
        itemBuilder: (context, i) => i == 0
            ? Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  GenderFilter(value: _gender, onChanged: (g) => setState(() => _gender = g)),
                  const SizedBox(height: 10),
                  Text(names.isEmpty ? context.tr('no_names') : context.tr('names_n', {'n': '${names.length}'}),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
              )
            : Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: NameTile(
                  name: names[i - 1],
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NameScreen(name: names[i - 1]))),
                ),
              ),
      ),
    );
  }
}
