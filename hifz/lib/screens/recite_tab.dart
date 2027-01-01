import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ear/match.dart' show heardKey;
import '../l10n/strings.dart';
import '../quran/quran.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'quiz_screen.dart' show showQuiz;
import 'range_sheet.dart';
import 'start.dart';

class ReciteTab extends StatefulWidget {
  const ReciteTab({super.key});
  @override
  State<ReciteTab> createState() => _ReciteTabState();
}

class _ReciteTabState extends State<ReciteTab> {
  final _search = TextEditingController();
  bool _byJuz = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Sura> _found(AppState app) {
    final q = _search.text.trim();
    if (q.isEmpty) return app.quran.suras;
    String latin(String s) => s.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '').replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
    final n = int.tryParse(q.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}')), k = heardKey(q), l = latin(q);
    return [
      for (final s in app.quran.suras)
        if (n != null ? s.n == n : (k.isNotEmpty && heardKey(s.ar).contains(k)) || (l.isNotEmpty && latin(s.en).contains(l))) s,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), t = Theme.of(context);
    final suras = _found(app), next = app.nextRange, searching = _search.text.trim().isNotEmpty;
    return Measure(
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            sliver: SliverList.list(children: [
              if (!searching) ...[_Lead(range: next ?? app.stretch(1, 1), first: next == null), const SizedBox(height: 10), const _Ways()],
              const SizedBox(height: 16),
              TextField(
                key: const Key('search'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: context.t('search'),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: searching
                      ? IconButton(tooltip: context.t('close'), icon: const Icon(Icons.close), onPressed: () => setState(_search.clear))
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              if (!searching)
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [ButtonSegment(value: false, label: Text(context.t('suras'))), ButtonSegment(value: true, label: Text(context.t('juzs')))],
                  selected: {_byJuz},
                  onSelectionChanged: (v) => setState(() => _byJuz = v.first),
                ),
              const SizedBox(height: 6),
              if (searching && suras.isEmpty) Padding(padding: const EdgeInsets.all(12), child: Text(context.t('none_found'), style: t.textTheme.bodyMedium)),
            ]),
          ),
          if (_byJuz && !searching)
            SliverList.builder(itemCount: 30, itemBuilder: (_, i) => _JuzTile(i + 1))
          else
            SliverList.builder(itemCount: suras.length, itemBuilder: (_, i) => SuraTile(suras[i])),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

/// The one thing to do now.
class _Lead extends StatelessWidget {
  const _Lead({required this.range, required this.first});
  final Range range;
  final bool first;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), t = Theme.of(context), s = t.colorScheme;
    return Container(
      key: const Key('lead'),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(color: s.primaryContainer, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.t(first ? 'hello' : 'continue'), style: t.textTheme.bodyMedium?.copyWith(color: s.onPrimaryContainer)),
        const SizedBox(height: 4),
        Text(first ? context.t('start_here') : app.rangeText(range), style: t.textTheme.headlineSmall?.copyWith(color: s.onPrimaryContainer)),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('lead-go'),
            icon: const Icon(Icons.mic_none_rounded),
            label: Text(context.t('start')),
            onPressed: () => startRecital(context, range),
          ),
        ),
      ]),
    );
  }
}

/// The other things he can do here.
class _Ways extends StatelessWidget {
  const _Ways();
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context), s = t.colorScheme;
    Widget way(String key, IconData icon, VoidCallback go) => Expanded(
          child: Material(
            color: s.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: s.outlineVariant)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key(key),
              onTap: go,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                child: Column(children: [
                  Icon(icon, size: 26, color: s.primary),
                  const SizedBox(height: 8),
                  Text(context.t(key), textAlign: TextAlign.center, style: t.textTheme.bodySmall?.copyWith(color: s.onSurface, fontWeight: FontWeight.w600, height: 1.3)),
                ]),
              ),
            ),
          ),
        );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        way('go_learn', Icons.repeat_rounded, () => showRange(context, context.read<AppState>().newRange, learn: true)),
        const SizedBox(width: 10),
        way('go_quiz', Icons.quiz_outlined, () => showQuiz(context)),
        const SizedBox(width: 10),
        way('go_find', Icons.graphic_eq_rounded, () => startFind(context)),
      ]),
    );
  }
}

class SuraTile extends StatelessWidget {
  const SuraTile(this.sura, {super.key, this.part});
  final Sura sura;
  final Range? part;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), t = Theme.of(context), r = part ?? Range(sura.n, 1, sura.count);
    final held = app.memory.heldIn(r);
    return InkWell(
      key: Key('sura-${sura.n}'),
      onTap: () => showRange(context, part ?? app.stretch(sura.n, 1), within: part),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(children: [
          SizedBox(width: 40, child: Text('${sura.n}', style: t.textTheme.titleMedium?.copyWith(color: t.colorScheme.primary))),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(part == null ? app.suraName(sura.n) : app.rangeText(r), style: t.textTheme.titleMedium),
              if (held > 0) ...[
                Text(context.t('held_of', {'a': held, 'b': r.count}), style: t.textTheme.bodySmall),
                const SizedBox(height: 6),
                Fill(held / r.count, height: 5),
              ] else
                Text(versesText(app.lang, r.count), style: t.textTheme.bodySmall),
            ]),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, color: t.colorScheme.onSurfaceVariant),
        ]),
      ),
    );
  }
}

class _JuzTile extends StatelessWidget {
  const _JuzTile(this.n);
  final int n;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), parts = app.quran.juz(n), t = Theme.of(context);
    final all = parts.fold(0, (a, r) => a + r.count), held = parts.fold(0, (a, r) => a + app.memory.heldIn(r));
    return Theme(
      data: t.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: PageStorageKey('juz-$n'),
        tilePadding: const EdgeInsets.symmetric(horizontal: 20),
        title: Text(context.t('juz', {'n': n}), style: t.textTheme.titleMedium),
        subtitle: Text(held > 0 ? context.t('held_of', {'a': held, 'b': all}) : '${app.rangeText(parts.first)}${parts.length > 1 ? ' … ${app.suraName(parts.last.s)}' : ''}', style: t.textTheme.bodySmall),
        children: [for (final r in parts) SuraTile(app.quran.sura(r.s), part: r)],
      ),
    );
  }
}
