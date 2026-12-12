import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:provider/provider.dart';

import '../data/geo.dart';
import '../data/job.dart';
import '../data/terms.dart';
import '../l10n/strings.dart';
import '../services/job_alerts.dart';
import '../services/jobs_service.dart';
import '../services/world_jobs.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'job_detail_screen.dart';

enum JobsSource { world, remote, saved }

class JobsScreen extends StatefulWidget {
  const JobsScreen({super.key});
  @override
  State<JobsScreen> createState() => JobsScreenState();
}

class JobsScreenState extends State<JobsScreen> {
  final _q = TextEditingController();
  JobsSource _src = JobsSource.world;
  String _cat = '';
  bool _started = false;
  bool _loading = false;
  bool _error = false;
  int _req = 0;
  Timer? _debounce;

  List<Job> _world = const [];
  List<Job> _shown = const [];
  bool _exact = true;
  List<Job> _remote = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  String get _cc => context.read<AppState>().jobsCountry;

  /// Called when the tab is first shown.
  void ensureLoaded() {
    if (!_started) _load();
  }

  /// From the search tab: show [query] jobs in [country] (an ISO code).
  void searchFor(String query, {String? country}) {
    _q.text = query;
    _src = JobsSource.world;
    _cat = '';
    if (country != null && country.isNotEmpty) context.read<AppState>().setJobsCountry(country);
    _load();
  }

  Future<void> _load({bool force = false}) async {
    _started = true;
    final id = ++_req;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      if (_src == JobsSource.remote) {
        final jobs = await context.read<JobsService>().search(_q.text);
        if (!mounted || id != _req) return;
        _remote = jobs;
      } else {
        final world = context.read<WorldJobsService>();
        unawaited(world.loadMeta().then((_) {
          if (mounted) setState(() {});
        }).catchError((_) {}));
        final jobs = await world.country(_cc, force: force);
        if (!mounted || id != _req) return;
        _world = jobs;
        _filter();
      }
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted || id != _req) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  void _filter() {
    final r = WorldJobsService.search(_world, query: _q.text, category: _cat);
    _shown = r.jobs;
    _exact = r.exact;
  }

  void _onQuery(String _) {
    if (_src != JobsSource.world) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(_filter);
    });
  }

  void _submit(String _) {
    if (_src == JobsSource.remote) {
      _load();
    } else {
      _debounce?.cancel();
      setState(_filter);
    }
  }

  void _setSource(JobsSource s) {
    if (s == _src) return;
    setState(() => _src = s);
    if (s == JobsSource.remote && _remote.isEmpty) _load();
    if (s == JobsSource.world && _world.isEmpty) _load();
  }

  Future<void> _pickCountry() async {
    final app = context.read<AppState>();
    final world = context.read<WorldJobsService>();
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _CountrySheet(world: world, current: app.jobsCountry),
    );
    if (picked == null || picked == app.jobsCountry) return;
    app.setJobsCountry(picked);
    _cat = '';
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final world = _src == JobsSource.world;
    final list = switch (_src) { JobsSource.world => _shown, JobsSource.remote => _remote, JobsSource.saved => app.saved };
    final title = world ? context.t('jobs_title') : _src == JobsSource.remote ? context.t('remote_title') : context.t('saved');
    final sub = world ? context.t('jobs_sub') : context.t('remote_sub');
    final busy = _loading && _src != JobsSource.saved;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => _load(force: true),
          child: CustomScrollView(slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              sliver: SliverList.list(children: [
                Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                if (_src != JobsSource.saved) ...[
                  const SizedBox(height: 2),
                  Text(sub, style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5)),
                ],
                const SizedBox(height: 10),
                SegmentedButton<JobsSource>(
                  key: const Key('jobs-source'),
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: JobsSource.world, icon: const Icon(Icons.public, size: 18), label: Text(context.t('src_world'))),
                    ButtonSegment(value: JobsSource.remote, icon: const Icon(Icons.laptop_mac, size: 18), label: Text(context.t('src_remote'))),
                    ButtonSegment(
                        value: JobsSource.saved,
                        icon: const Icon(Icons.bookmark_border, size: 18),
                        label: Text('${app.saved.length}', key: const Key('saved-filter'))),
                  ],
                  selected: {_src},
                  onSelectionChanged: (s) => _setSource(s.first),
                ),
                if (_src != JobsSource.saved) ...[
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('jobs-q'),
                    controller: _q,
                    textInputAction: TextInputAction.search,
                    onChanged: _onQuery,
                    onSubmitted: _submit,
                    decoration: InputDecoration(
                      hintText: context.t(world ? 'jobs_search' : 'remote_search'),
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _q.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _q.clear();
                                _submit('');
                              }),
                    ),
                  ),
                ],
                if (world) ...[
                  const SizedBox(height: 10),
                  Row(children: [
                    ActionChip(
                      key: const Key('country'),
                      avatar: Text(flagOf(app.jobsCountry == 'REMOTE' ? '' : app.jobsCountry)),
                      label: Text(countryName(app.jobsCountry, app.lang), style: const TextStyle(fontWeight: FontWeight.w700)),
                      onPressed: _pickCountry,
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.expand_more, color: scheme.onSurfaceVariant),
                    const Spacer(),
                    if (!busy && !_error)
                      Text(context.t('count', {'n': _num(_shown.length, app.lang)}),
                          style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
                  ]),
                  if (_world.isNotEmpty) _CategoryRow(jobs: _world, selected: _cat, onSelect: (c) => setState(() {
                        _cat = c;
                        _filter();
                      })),
                ],
                if (_src != JobsSource.saved) _AlertRow(query: _q.text.trim(), country: world ? app.jobsCountry : 'REMOTE_FEEDS'),
                if (world && !_exact && _shown.isNotEmpty && !busy)
                  Padding(
                    padding: const EdgeInsets.only(top: 2, bottom: 4),
                    child: Text(context.t('near'), style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
                  ),
              ]),
            ),
            if (busy)
              const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
            else if (_error && _src != JobsSource.saved)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyHint(
                  icon: Icons.wifi_off,
                  text: context.t('jobs_error'),
                  action: FilledButton(onPressed: () => _load(force: true), child: Text(context.t('retry'))),
                ),
              )
            else if (list.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyHint(
                  icon: _src == JobsSource.saved ? Icons.bookmark_border : Icons.search_off,
                  text: context.t(switch (_src) { JobsSource.saved => 'no_saved', JobsSource.remote => 'no_jobs', JobsSource.world => 'no_world' }),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                sliver: SliverList.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => JobCard(job: list[i]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

String _num(int n, String lang) => NumberFormat.decimalPattern('en').format(n);

/// Horizontal field chips, only for fields that have jobs, largest first.
class _CategoryRow extends StatelessWidget {
  final List<Job> jobs;
  final String selected;
  final ValueChanged<String> onSelect;
  const _CategoryRow({required this.jobs, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final counts = <String, int>{};
    for (final j in jobs) {
      counts[j.category] = (counts[j.category] ?? 0) + 1;
    }
    final keys = counts.keys.where(categories.containsKey).toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(top: 6),
        children: [
          ChoiceChip(label: Text(context.t('all_cats')), selected: selected.isEmpty, onSelected: (_) => onSelect('')),
          for (final k in keys) ...[
            const SizedBox(width: 6),
            ChoiceChip(
              key: Key('cat-$k'),
              label: Text('${categoryName(k, lang)} (${counts[k]})'),
              selected: selected == k,
              onSelected: (_) => onSelect(selected == k ? '' : k),
            ),
          ],
        ],
      ),
    );
  }
}

class _CountrySheet extends StatefulWidget {
  final WorldJobsService world;
  final String current;
  const _CountrySheet({required this.world, required this.current});
  @override
  State<_CountrySheet> createState() => _CountrySheetState();
}

class _CountrySheetState extends State<_CountrySheet> {
  final _q = TextEditingController();
  Map<String, int> _counts = const {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _counts = widget.world.meta?.countries ?? const {};
    _loading = _counts.isEmpty;
    widget.world.loadMeta().then((m) {
      if (mounted) setState(() => _counts = m.countries);
    }).catchError((_) {}).whenComplete(() {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    const gulf = ['SA', 'AE', 'QA', 'KW', 'BH', 'OM', 'EG'];
    final codes = _counts.isNotEmpty ? _counts.keys.toList() : [...gulf, 'REMOTE', 'US', 'GB', 'DE', 'IN'];
    // Gulf and Egypt first, then by number of jobs
    codes.sort((a, b) {
      final ga = gulf.indexOf(a), gb = gulf.indexOf(b);
      if (ga >= 0 || gb >= 0) return (ga < 0 ? 99 : ga).compareTo(gb < 0 ? 99 : gb);
      if (a == 'REMOTE' || b == 'REMOTE') return a == 'REMOTE' ? -1 : 1;
      return (_counts[b] ?? 0).compareTo(_counts[a] ?? 0);
    });
    final q = normalize(_q.text);
    final shown = q.isEmpty
        ? codes
        : codes.where((c) => normalize('${countryName(c, 'ar')} ${countryName(c, 'en')} $c').contains(q)).toList();
    return SizedBox(
      height: MediaQuery.of(context).size.height * .8,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.t('pick_country'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            TextField(
              controller: _q,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(hintText: context.t('search_country'), prefixIcon: const Icon(Icons.search)),
            ),
          ]),
        ),
        if (_loading) const LinearProgressIndicator(),
        Expanded(
          child: ListView.builder(
            itemCount: shown.length,
            itemBuilder: (_, i) {
              final c = shown[i];
              final n = _counts[c];
              return ListTile(
                key: Key('cc-$c'),
                leading: Text(c == 'REMOTE' ? '🌐' : flagOf(c), style: const TextStyle(fontSize: 24)),
                title: Text(countryName(c, lang), style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: n == null ? null : Text(_num(n, lang), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                selected: c == widget.current,
                onTap: () => Navigator.of(context).pop(c),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class JobCard extends StatelessWidget {
  final Job job;
  const JobCard({super.key, required this.job});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final saved = app.isSaved(job);
    final when = job.posted == null ? '' : relativeDate(job.posted!, app.lang);
    final fresh = job.posted != null && DateTime.now().difference(job.posted!).inHours < 48;
    final type = job.isWorld ? typeName(job.type, app.lang) : '';
    final cat = job.isWorld ? categoryName(job.category, app.lang) : '';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => JobDetailScreen(job: job))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CompanyBadge(name: job.company),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Text(job.title,
                        textDirection: textDir(job.title),
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, height: 1.35),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                  ),
                  if (fresh)
                    Container(
                      margin: const EdgeInsetsDirectional.only(start: 6, top: 2),
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                      decoration: BoxDecoration(color: scheme.secondary.withValues(alpha: .15), borderRadius: BorderRadius.circular(8)),
                      child: Text(context.t('new'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: scheme.secondary)),
                    ),
                ]),
                Text(job.company,
                    textDirection: textDir(job.company),
                    style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Wrap(spacing: 10, runSpacing: 2, children: [
                  if (placeOf(job, app.lang).isNotEmpty) _meta(context, Icons.place_outlined, placeOf(job, app.lang)),
                  if (job.salary.isNotEmpty) _meta(context, Icons.payments_outlined, job.salary),
                  if (type.isNotEmpty) _meta(context, Icons.badge_outlined, type),
                  if (when.isNotEmpty) _meta(context, Icons.schedule, when),
                ]),
                const SizedBox(height: 2),
                Text(cat.isNotEmpty ? cat : context.t('via', {'s': job.source}),
                    style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
              ]),
            ),
            IconButton(
              tooltip: context.t(saved ? 'unsave' : 'save'),
              icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, color: saved ? scheme.secondary : null),
              onPressed: () => app.toggleSaved(job),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _meta(BuildContext context, IconData icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 3),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 180),
          child: Text(text,
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
      ]);
}

/// Where the job is: the ad's own location, plus the country when the ad does not name it.
String placeOf(Job j, String lang) {
  if (!j.isWorld) return j.location;
  final cn = j.country == 'REMOTE' ? '' : countryName(j.country, lang);
  final loc = j.location.trim();
  final remote = j.remote ? (lang == 'ar' ? 'عن بُعد' : 'Remote') : '';
  if (loc.isEmpty) return [cn, remote].where((s) => s.isNotEmpty).join(' · ');
  const alias = {
    'SA': ['ksa', 'saudi'],
    'AE': ['uae', 'emirates', 'dubai', 'abu dhabi'],
    'US': ['usa', 'united states'],
    'GB': ['uk', 'united kingdom', 'england', 'london'],
  };
  final low = ' ${normalize(loc)} ';
  final hasCountry = cn.isEmpty ||
      low.contains(normalize(countryName(j.country, 'en'))) ||
      loc.contains(cn) ||
      (alias[j.country] ?? const []).any((a) => low.contains(' $a ') || low.contains(' $a,'));
  return hasCountry ? loc : '$loc، $cn';
}

TextDirection textDir(String s) => RegExp('[؀-ۿ]').hasMatch(s) ? TextDirection.rtl : TextDirection.ltr;

class CompanyBadge extends StatelessWidget {
  final String name;
  final double size;
  const CompanyBadge({super.key, required this.name, this.size = 46});
  static const _palette = [Color(0xFF2E2391), Color(0xFFFF7A45), Color(0xFF0E8A6A), Color(0xFF1F6FD1), Color(0xFFB43C8E), Color(0xFF7A5BD8)];
  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    final color = _palette[name.hashCode.abs() % _palette.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(size * .3)),
      child: Text(letter, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: size * .42)),
    );
  }
}

String relativeDate(DateTime d, String lang) {
  final days = DateTime.now().difference(d.toLocal()).inDays;
  if (lang == 'ar') {
    if (days <= 0) return 'اليوم';
    if (days == 1) return 'أمس';
    if (days == 2) return 'قبل يومين';
    if (days <= 10) return 'قبل $days أيام';
    if (days < 30) return 'قبل $days يوماً';
    return DateFormat('d MMM', 'ar').format(d.toLocal());
  }
  if (days <= 0) return 'today';
  if (days == 1) return 'yesterday';
  if (days < 30) return '$days days ago';
  return DateFormat('d MMM', 'en').format(d.toLocal());
}

/// "Notify me daily about new jobs for this search" switch.
class _AlertRow extends StatefulWidget {
  const _AlertRow({required this.query, required this.country});
  final String query;

  /// Country code, or REMOTE_FEEDS for the remote tab.
  final String country;
  @override
  State<_AlertRow> createState() => _AlertRowState();
}

class _AlertRowState extends State<_AlertRow> {
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final on = app.prefs.getBool(alertOnKey) ?? false;
    final saved = app.prefs.getString(alertQueryKey) ?? '';
    final savedCc = app.prefs.getString(alertCountryKey) ?? 'REMOTE_FEEDS';
    final scheme = Theme.of(context).colorScheme;
    final label = on
        ? context.t('alert_on', {'q': saved.isEmpty ? context.t('all') : saved})
        : context.t('alert_off');
    return Row(children: [
      Icon(on ? Icons.notifications_active : Icons.notifications_none, size: 20, color: on ? scheme.primary : scheme.onSurfaceVariant),
      const SizedBox(width: 8),
      Expanded(child: Text(label, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant))),
      Switch(
        key: const Key('job-alert'),
        value: on && saved == widget.query && savedCc == widget.country,
        onChanged: (v) async {
          final messenger = ScaffoldMessenger.of(context);
          final denied = context.tr('enable_notif');
          await setJobAlert(app.prefs, on: v, query: widget.query, country: widget.country);
          if (v) {
            final ok = await JobNotifier.instance.requestPermission();
            if (!ok) messenger.showSnackBar(SnackBar(content: Text(denied)));
          }
          if (mounted) setState(() {});
        },
      ),
    ]);
  }
}
