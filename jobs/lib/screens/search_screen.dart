import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/sites.dart';
import '../l10n/strings.dart';
import '../main.dart';
import '../services/world_jobs.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => SearchScreenState();
}

class SearchScreenState extends State<SearchScreen> {
  late final TextEditingController _target;
  bool _loading = false;

  /// The title the site buttons search with (target, or a tapped suggestion).
  String? _active;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _target = TextEditingController(text: app.target.isNotEmpty ? app.target : app.cv.title);
    _target.addListener(_onTarget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _prefetch(app.country));
  }

  void _onTarget() {
    if (mounted) setState(() {});
  }

  /// Loads the country's jobs in the background so the count shows here.
  void _prefetch(String cc) {
    if (!mounted) return;
    context.read<WorldJobsService>().country(cc).then((_) {
      if (mounted) setState(() {});
    }).catchError((_) {});
  }

  void _showJobs(String cc) {
    FocusScope.of(context).unfocus();
    HomeShell.of(context)?.openJobs(_query, country: cc);
  }

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  String get _query => (_active ?? _target.text).trim();

  Future<void> makePlan() async {
    final app = context.read<AppState>();
    final target = _target.text.trim();
    if (target.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('need_target'))));
      return;
    }
    FocusScope.of(context).unfocus();
    app.setTarget(target);
    setState(() => _loading = true);
    final c = countryByCode(app.country);
    final plan = await runAi(context, (ai) => ai.searchPlan(target, c.en, app.lang, cv: app.cv.isEmpty ? null : app.cv));
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (plan != null && !plan.isEmpty) _active = null;
    });
    if (plan != null && !plan.isEmpty) app.setPlan(plan, target);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = countryByCode(app.country);
    final scheme = Theme.of(context).colorScheme;
    final plan = app.plan;
    final sites = jobSites.where((s) => s.available(c)).toList();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _Hero(title: context.t('search_title'), sub: context.t('search_sub')),
            const SizedBox(height: 14),
            TextField(
              key: const Key('target'),
              controller: _target,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() => _active = null),
              onSubmitted: (_) => makePlan(),
              decoration: InputDecoration(
                labelText: context.t('target'),
                hintText: context.t('target_hint'),
                prefixIcon: const Icon(Icons.work_outline),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: countries.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final x = countries[i];
                  return ChoiceChip(
                    key: Key('country-${x.code}'),
                    label: Text('${x.flag} ${x.name(app.lang)}'),
                    selected: x.code == app.country,
                    onSelected: (_) {
                      app.setCountry(x.code);
                      _prefetch(x.code);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const Key('show-jobs'),
              onPressed: () => _showJobs(c.code),
              icon: const Icon(Icons.work_outline),
              label: Text(context.t('show_jobs', {'c': c.name(app.lang)})),
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
            ),
            Builder(builder: (context) {
              final all = context.read<WorldJobsService>().cached(c.code);
              if (all == null) return const SizedBox(height: 4);
              final n = WorldJobsService.search(all, query: _query).jobs.length;
              return Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 2),
                child: Text(context.t('jobs_now', {'n': '$n'}),
                    key: const Key('jobs-now'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
              );
            }),
            const SizedBox(height: 8),
            AiButton(key: const Key('plan'), label: context.t('make_plan'), loading: _loading, onPressed: makePlan),
            if (!app.cv.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(context.t('plan_from_cv'),
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              ),
            SectionTitle(context.t('search_on')),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (_query.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(context.t('search_for', {'q': _query}),
                          style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final s in sites) SiteButton(name: s.name, onTap: () => openLink(s.build(_query, c))),
                  ]),
                  const SizedBox(height: 8),
                  Text(context.t('sites_note'), style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                ]),
              ),
            ),
            if (plan != null && !plan.isEmpty) ...[
              SectionTitle(context.t('titles_ar')),
              Text(context.t('tap_title'), style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              const SizedBox(height: 6),
              _titles(plan.titlesAr),
              SectionTitle(context.t('titles_en')),
              _titles(plan.titlesEn),
              if (plan.titlesEn.isNotEmpty) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('title-jobs'),
                  onPressed: () => HomeShell.of(context)?.openJobs(_active ?? plan.titlesEn.first, country: c.code),
                  icon: const Icon(Icons.public),
                  label: Text(context.t('remote_cta')),
                ),
              ],
              if (plan.keywords.isNotEmpty) ...[
                SectionTitle(context.t('keywords')),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final k in plan.keywords)
                    Chip(label: Text(k), visualDensity: VisualDensity.compact, backgroundColor: scheme.surfaceContainerHigh),
                ]),
              ],
              if (plan.tips.isNotEmpty) ...[
                SectionTitle(context.t('tips', {'c': c.name(app.lang)})),
                AiOutput(
                  text: plan.tips.map((e) => '• $e').join('\n'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final tip in plan.tips)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 3),
                            child: Icon(Icons.lightbulb_outline, size: 18, color: AppColors.teal),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(tip, style: const TextStyle(height: 1.6))),
                        ]),
                      ),
                  ]),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _titles(List<String> list) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final t in list)
          ChoiceChip(
            label: Text(t),
            selected: _active == t,
            onSelected: (v) => setState(() => _active = v ? t : null),
          ),
      ]);
}

class _Hero extends StatelessWidget {
  final String title;
  final String sub;
  const _Hero({required this.title, required this.sub});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            colors: [AppColors.navy, Color(0xFF4B3BD6)],
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
          ),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(sub, style: const TextStyle(color: Color(0xFFDAD6FF), height: 1.6, fontSize: 13.5)),
            ]),
          ),
          const SizedBox(width: 10),
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: AppColors.teal, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.auto_awesome, color: Colors.white),
          ),
        ]),
      );
}
