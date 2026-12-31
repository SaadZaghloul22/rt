import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../engine/heirs.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../services/store_prompts.dart';
import '../widgets/common.dart';
import 'result_screen.dart';

class CalcScreen extends StatelessWidget {
  const CalcScreen({super.key});

  static void openResult(BuildContext context) {
    final app = context.read<AppState>();
    if (app.heirs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('no_heirs'))));
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    ScaffoldMessenger.of(context).clearSnackBars(); // an earlier "add an heir" would cover the buttons
    StorePrompts.success();
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ResultScreen(school: app.school, gender: app.gender, counts: app.heirs, estate: app.estate),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lang = app.lang;
    return Column(children: [
      Expanded(
        child: ListView(
          key: const Key('calc-list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(colors: [AppColors.indigo, AppColors.indigoDeep], begin: Alignment.topLeft, end: Alignment.bottomRight),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.balance, color: AppColors.gold, size: 26),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(context.t('hero_title'), style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                  ),
                ]),
                const SizedBox(height: 4),
                Text(context.t('hero_sub'), style: TextStyle(color: Colors.white.withValues(alpha: .82), fontSize: 13, height: 1.55)),
              ]),
            ),
            SectionTitle(context.t('law')),
            SegmentedButton<School>(
              key: const Key('law'),
              segments: [
                ButtonSegment(value: School.saudi, label: Text('🇸🇦 ${context.t('law_saudi')}')),
                ButtonSegment(value: School.egypt, label: Text('🇪🇬 ${context.t('law_egypt')}')),
              ],
              selected: {app.school},
              onSelectionChanged: (s) => app.setSchool(s.first),
            ),
            const SizedBox(height: 4),
            Text(context.t(app.school == School.saudi ? 'law_saudi_full' : 'law_egypt_full'),
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .6))),
            SectionTitle(context.t('deceased')),
            SegmentedButton<Gender>(
              key: const Key('gender'),
              segments: [
                ButtonSegment(value: Gender.male, icon: const Icon(Icons.man), label: Text(context.t('male'))),
                ButtonSegment(value: Gender.female, icon: const Icon(Icons.woman), label: Text(context.t('female'))),
              ],
              selected: {app.gender},
              onSelectionChanged: (s) => app.setGender(s.first),
            ),
            for (final g in heirGroups.entries) ...[
              SectionTitle(context.t(g.key)),
              Card(
                child: Column(children: [
                  for (final (i, h) in g.value.where((h) => h.allowedFor(app.gender)).indexed) ...[
                    if (i > 0) Divider(height: 1, indent: 14, endIndent: 14, color: Theme.of(context).colorScheme.outlineVariant),
                    _HeirRow(heir: h, lang: lang),
                  ],
                ]),
              ),
            ],
            SectionTitle(context.t('estate')),
            _EstateCard(key: ValueKey(app.estateRev)),
          ],
        ),
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
        ),
        child: Row(children: [
          Expanded(
            child: FilledButton.icon(
              key: const Key('calc-btn'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.calculate_outlined),
              label: Text(app.heirs.isEmpty ? context.t('calculate') : '${context.t('calculate')} · ${context.t('heirs_count', {'n': '${app.heirs.values.fold(0, (a, b) => a + b)}'})}'),
              onPressed: () => openResult(context),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.outlined(
            tooltip: context.t('clear'),
            icon: const Icon(Icons.restart_alt),
            onPressed: app.heirs.isEmpty && app.estate.total == 0 ? null : app.clear,
          ),
        ]),
      ),
    ]);
  }
}

class _HeirRow extends StatelessWidget {
  final Heir heir;
  final String lang;
  const _HeirRow({required this.heir, required this.lang});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.count(heir);
    final single = heir.maxCount == 1;
    final on = c > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
      child: Row(children: [
        Expanded(
          child: Text(heirName(lang, heir),
              style: TextStyle(fontSize: 14.5, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? Theme.of(context).colorScheme.primary : null)),
        ),
        if (single)
          Switch(key: Key('add-${heir.name}'), value: on, onChanged: (v) => app.setCount(heir, v ? 1 : 0))
        else ...[
          IconButton(
            key: Key('sub-${heir.name}'),
            visualDensity: VisualDensity.compact,
            onPressed: c > 0 ? () => app.setCount(heir, c - 1) : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          SizedBox(
            width: 28,
            child: Text('$c', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: on ? null : Colors.grey)),
          ),
          IconButton(
            key: Key('add-${heir.name}'),
            visualDensity: VisualDensity.compact,
            onPressed: c < heir.maxCount ? () => app.setCount(heir, c + 1) : null,
            icon: Icon(Icons.add_circle, color: Theme.of(context).colorScheme.primary),
          ),
        ],
      ]),
    );
  }
}

class _EstateCard extends StatefulWidget {
  const _EstateCard({super.key});

  @override
  State<_EstateCard> createState() => _EstateCardState();
}

class _EstateCardState extends State<_EstateCard> {
  late final AppState app = context.read<AppState>();
  late final total = TextEditingController(text: _t(app.estate.total));
  late final funeral = TextEditingController(text: _t(app.estate.funeral));
  late final debts = TextEditingController(text: _t(app.estate.debts));
  late final will = TextEditingController(text: _t(app.estate.will));

  static String _t(double v) => v == 0 ? '' : fmt(v).replaceAll(',', '');

  @override
  void dispose() {
    for (final c in [total, funeral, debts, will]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() => app.setEstate(Estate(
        total: parseNum(total.text) ?? 0,
        funeral: parseNum(funeral.text) ?? 0,
        debts: parseNum(debts.text) ?? 0,
        will: parseNum(will.text) ?? 0,
      ));

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AppState>();
    Widget field(TextEditingController c, String label, Key key) => TextField(
          key: key,
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label),
          onChanged: (_) => _save(),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          field(total, context.t('estate_total'), const Key('estate-total')),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: field(funeral, context.t('funeral'), const Key('estate-funeral'))),
            const SizedBox(width: 10),
            Expanded(child: field(debts, context.t('debts'), const Key('estate-debts'))),
          ]),
          const SizedBox(height: 10),
          field(will, context.t('will'), const Key('estate-will')),
          if (a.estate.willCapped) ...[
            const SizedBox(height: 8),
            NoteBox(context.t('will_capped'), color: AppColors.warn),
          ],
        ]),
      ),
    );
  }
}
