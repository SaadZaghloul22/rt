import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/dictionary.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'entry_screen.dart';
import 'settings_screen.dart';

class SearchScreen extends StatefulWidget {
  final VoidCallback onInterpret;
  const SearchScreen({super.key, required this.onInterpret});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctl = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  String _query = '';
  List<SearchHit> _hits = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _ctl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () => _run(v));
  }

  void _run(String v) {
    final dict = context.read<DictionaryStore>().dict;
    if (!mounted || dict == null) return;
    final q = v.trim();
    setState(() {
      _query = q;
      _hits = q.isEmpty ? const [] : dict.search(q);
    });
  }

  void _pick(String q) {
    _ctl.text = q;
    _ctl.selection = TextSelection.collapsed(offset: q.length);
    _run(q);
    context.read<AppState>().addRecent(q);
    _focus.unfocus();
  }

  void _open(Entry e) {
    if (_query.isNotEmpty) context.read<AppState>().addRecent(_query);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => EntryScreen(entry: e, onInterpret: widget.onInterpret)));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<DictionaryStore>();
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: Container(
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 18, 20, 22),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [AppColors.indigo, AppColors.indigoDeep],
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.nightlight_round, color: AppColors.gold, size: 26),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(context.t('hero_title'),
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                ),
                IconButton(
                  key: const Key('settings-btn'),
                  tooltip: context.t('settings'),
                  color: Colors.white,
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                ),
              ]),
              const SizedBox(height: 6),
              Text(context.t('hero_sub'), style: TextStyle(color: Colors.white.withValues(alpha: .82), height: 1.6)),
              const SizedBox(height: 16),
              TextField(
                key: const Key('search-field'),
                controller: _ctl,
                focusNode: _focus,
                onChanged: _onChanged,
                onSubmitted: (v) {
                  _run(v);
                  context.read<AppState>().addRecent(v);
                },
                textInputAction: TextInputAction.search,
                style: TextStyle(color: scheme.onSurface),
                decoration: InputDecoration(
                  hintText: context.t('search_hint'),
                  fillColor: scheme.surface,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _ctl.clear();
                            _run('');
                          },
                        ),
                ),
              ),
            ]),
          ),
        ),
        if (!store.ready)
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverToBoxAdapter(
              child: store.error != null
                  ? EmptyState(icon: Icons.error_outline, text: context.t('dict_error'))
                  : Column(children: [
                      Text(context.t('loading_dict')),
                      const SizedBox(height: 12),
                      const SkeletonList(),
                    ]),
            ),
          )
        else if (_query.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            sliver: SliverList.list(children: [
              if (app.recent.isNotEmpty) ...[
                SectionTitle(
                  context.t('recent'),
                  trailing: TextButton(onPressed: app.clearRecent, child: Text(context.t('clear'))),
                ),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final r in app.recent)
                    ActionChip(avatar: const Icon(Icons.history, size: 16), label: Text(r), onPressed: () => _pick(r)),
                ]),
              ],
              SectionTitle(context.t('popular')),
              Directionality(
                textDirection: TextDirection.rtl,
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final p in popularSymbols) ActionChip(label: Text(p), onPressed: () => _pick(p)),
                ]),
              ),
              if (store.dict != null) ...[
                const SizedBox(height: 16),
                _SymbolOfDay(dict: store.dict!, onOpen: _open),
              ],
              const SizedBox(height: 16),
              _InterpretBanner(onTap: widget.onInterpret),
              const SizedBox(height: 12),
              Card(
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    key: const Key('adab-tile'),
                    leading: const Icon(Icons.menu_book_outlined),
                    title: Text(context.t('adab_guide'), style: const TextStyle(fontWeight: FontWeight.w800)),
                    childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    children: const [AdabCard(good: true), SizedBox(height: 8), AdabCard()],
                  ),
                ),
              ),
            ]),
          )
        else ...[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
            sliver: SliverToBoxAdapter(
              child: Text(context.t('results', {'n': '${_hits.length}'}),
                  style: TextStyle(color: scheme.onSurface.withValues(alpha: .65), fontWeight: FontWeight.w600)),
            ),
          ),
          if (_hits.isEmpty)
            SliverToBoxAdapter(
              child: Column(children: [
                EmptyState(icon: Icons.travel_explore, text: context.t('no_results')),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _InterpretBanner(onTap: widget.onInterpret)),
              ]),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverList.separated(
                itemCount: _hits.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final h = _hits[i];
                  return EntryTile(entry: h.entry, at: h.at, len: h.len, onTap: () => _open(h.entry));
                },
              ),
            ),
        ],
      ],
    );
  }
}

class _InterpretBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _InterpretBanner({required this.onTap});

  @override
  Widget build(BuildContext context) => Card(
        color: AppColors.gold.withValues(alpha: .14),
        child: ListTile(
          key: const Key('interpret-banner'),
          onTap: onTap,
          leading: const Icon(Icons.auto_awesome, color: AppColors.gold),
          title: Text(context.t('interpret_cta'), style: const TextStyle(fontWeight: FontWeight.w800)),
          trailing: const Icon(Icons.chevron_right),
        ),
      );
}


/// One entry a day, the same for everyone on that date.
class _SymbolOfDay extends StatelessWidget {
  final DreamDictionary dict;
  final void Function(Entry) onOpen;
  const _SymbolOfDay({required this.dict, required this.onOpen});

  static Entry? pick(DreamDictionary dict, DateTime day) {
    final pool = [for (final e in dict.entries) if (e.text.length > 120 && e.term.length < 18) e];
    if (pool.isEmpty) return null;
    final n = DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/ 86400000;
    return pool[(n * 7919) % pool.length];
  }

  @override
  Widget build(BuildContext context) {
    final e = pick(dict, DateTime.now());
    if (e == null) return const SizedBox.shrink();
    final excerpt = e.text.length > 170 ? '${e.text.substring(0, 170).trim()}…' : e.text;
    return Card(
      key: const Key('symbol-of-day'),
      color: AppColors.gold.withValues(alpha: .12),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => onOpen(e),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.wb_twilight_rounded, color: AppColors.gold),
              const SizedBox(width: 8),
              Text(context.t('symbol_of_day'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
            const SizedBox(height: 6),
            Text(e.term, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19)),
            const SizedBox(height: 4),
            Text(excerpt, textDirection: TextDirection.rtl, style: const TextStyle(height: 1.7, fontSize: 14)),
            const SizedBox(height: 6),
            Text(context.t(e.source == Source.nabulsi ? 'nabulsi' : 'ibn_sirin'),
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .6))),
          ]),
        ),
      ),
    );
  }
}
