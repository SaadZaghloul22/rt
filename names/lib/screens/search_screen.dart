import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/arabic.dart';
import '../core/theme.dart';
import '../data/names.dart';
import '../l10n/strings.dart';
import '../services/ai_service.dart';
import '../services/name_ai.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'name_screen.dart';
import 'settings_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctl = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  String _query = '';
  List<NameHit> _hits = const [];
  bool _asking = false;
  String? _aiError;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () => _run(v));
  }

  void _run(String v) {
    final db = context.read<NamesStore>().db;
    if (!mounted || db == null) return;
    final q = v.trim();
    setState(() {
      _query = q;
      _aiError = null;
      _hits = q.isEmpty ? const [] : db.search(q);
    });
  }

  void _pick(String q) {
    _ctl.text = q;
    _ctl.selection = TextSelection.collapsed(offset: q.length);
    _run(q);
    _focus.unfocus();
  }

  void _open(NameEntry n) {
    if (_query.isNotEmpty) context.read<AppState>().addRecent(_query);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => NameScreen(name: n)));
  }

  Future<void> _askAi() async {
    final q = _query;
    final app = context.read<AppState>();
    final cached = app.aiNames[Ar.nameKey(q)];
    if (cached != null) {
      _open(cached);
      return;
    }
    setState(() {
      _asking = true;
      _aiError = null;
    });
    String? err;
    NameEntry? found;
    try {
      found = await context.read<NameAi>().lookup(q);
      if (found == null) err = 'ai_unknown';
    } on AiException catch (e) {
      err = e.offline ? 'ai_offline' : (e.busy ? 'ai_busy' : 'ai_failed');
    } catch (_) {
      err = 'ai_failed';
    }
    if (!mounted) return;
    setState(() {
      _asking = false;
      _aiError = err;
    });
    if (found != null) {
      app.rememberAi(found);
      _open(found);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NamesStore>();
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final db = store.db;
    final exact = _hits.isNotEmpty && _hits.first.score == 100;
    final byName = _hits.where((h) => !h.byMeaning).toList();
    final byMeaning = _hits.where((h) => h.byMeaning).toList();
    final today = db?.ofTheDay(DateTime.now());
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
                const Icon(Icons.auto_stories_rounded, color: AppColors.gold, size: 26),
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
                  app.addRecent(v);
                },
                textInputAction: TextInputAction.search,
                style: TextStyle(color: scheme.onSurface, fontSize: 17),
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
                  ? EmptyState(icon: Icons.error_outline, text: context.t('load_error'))
                  : const SkeletonList(),
            ),
          )
        else if (_query.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            sliver: SliverList.list(children: [
              const RateCard(),
              if (today != null) ...[
                SectionTitle(context.t('name_of_day')),
                GestureDetector(onTap: () => _open(today), child: NameCard(name: today)),
              ],
              if (app.recent.isNotEmpty) ...[
                SectionTitle(context.t('recent'),
                    trailing: TextButton(onPressed: app.clearRecent, child: Text(context.t('clear')))),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final r in app.recent)
                    ActionChip(avatar: const Icon(Icons.history, size: 16), label: Text(r), onPressed: () => _pick(r)),
                ]),
              ],
              SectionTitle(context.t('popular')),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final p in popularNames) ActionChip(label: Text(p), onPressed: () => _pick(p)),
              ]),
            ]),
          )
        else ...[
          if (!exact)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              sliver: SliverToBoxAdapter(
                child: Card(
                  color: AppColors.gold.withValues(alpha: .12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(context.t('not_found', {'q': _query}), style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        key: const Key('ask-ai'),
                        onPressed: _asking ? null : _askAi,
                        icon: _asking
                            ? const SizedBox(
                                width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.auto_awesome),
                        label: Text(context.t('ask_ai')),
                      ),
                      if (_aiError != null) ...[
                        const SizedBox(height: 8),
                        Text(context.t(_aiError!), style: const TextStyle(color: AppColors.warn)),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
            sliver: SliverToBoxAdapter(
              child: Text(context.t('results', {'n': '${byName.length}'}),
                  style: TextStyle(color: scheme.onSurface.withValues(alpha: .65), fontWeight: FontWeight.w600)),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            sliver: SliverList.separated(
              itemCount: byName.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => NameTile(name: byName[i].name, onTap: () => _open(byName[i].name)),
            ),
          ),
          if (byMeaning.isNotEmpty) ...[
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverToBoxAdapter(child: SectionTitle(context.t('by_meaning', {'q': _query}))),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverList.separated(
                itemCount: byMeaning.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => NameTile(name: byMeaning[i].name, onTap: () => _open(byMeaning[i].name)),
              ),
            ),
          ],
        ],
      ],
    );
  }
}
