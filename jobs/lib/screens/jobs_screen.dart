import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

import '../data/job.dart';
import '../l10n/strings.dart';
import '../services/job_alerts.dart';
import '../services/jobs_service.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'job_detail_screen.dart';

class JobsScreen extends StatefulWidget {
  const JobsScreen({super.key});
  @override
  State<JobsScreen> createState() => JobsScreenState();
}

class JobsScreenState extends State<JobsScreen> {
  final _q = TextEditingController();
  List<Job> _jobs = const [];
  bool _loading = false;
  bool _error = false;
  bool _started = false;
  bool _savedOnly = false;
  int _req = 0;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  /// Called when the tab is first shown, or from the search screen with a title.
  void ensureLoaded() {
    if (!_started) searchFor(_q.text);
  }

  Future<void> searchFor(String query) async {
    _started = true;
    if (_q.text != query) _q.text = query;
    final id = ++_req;
    setState(() {
      _loading = true;
      _error = false;
      _savedOnly = false;
    });
    try {
      final jobs = await context.read<JobsService>().search(query);
      if (!mounted || id != _req) return;
      setState(() {
        _jobs = jobs;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || id != _req) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final list = _savedOnly ? app.saved : _jobs;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => searchFor(_q.text),
          child: CustomScrollView(slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              sliver: SliverList.list(children: [
                Text(context.t('jobs_title'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(context.t('jobs_sub'), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.5)),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('jobs-q'),
                  controller: _q,
                  textInputAction: TextInputAction.search,
                  onSubmitted: searchFor,
                  decoration: InputDecoration(
                    hintText: context.t('jobs_search'),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: () => searchFor(_q.text)),
                  ),
                ),
                const SizedBox(height: 6),
                _AlertRow(query: _q.text.trim()),
                const SizedBox(height: 4),
                Row(children: [
                  ChoiceChip(label: Text(context.t('all')), selected: !_savedOnly, onSelected: (_) => setState(() => _savedOnly = false)),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    key: const Key('saved-filter'),
                    label: Text('${context.t('saved')} (${app.saved.length})'),
                    selected: _savedOnly,
                    onSelected: (_) => setState(() => _savedOnly = true),
                  ),
                ]),
                const SizedBox(height: 6),
              ]),
            ),
            if (_loading && !_savedOnly)
              const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
            else if (_error && !_savedOnly)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyHint(
                  icon: Icons.wifi_off,
                  text: context.t('jobs_error'),
                  action: FilledButton(onPressed: () => searchFor(_q.text), child: Text(context.t('retry'))),
                ),
              )
            else if (list.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyHint(
                  icon: _savedOnly ? Icons.bookmark_border : Icons.search_off,
                  text: context.t(_savedOnly ? 'no_saved' : 'no_jobs'),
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

class JobCard extends StatelessWidget {
  final Job job;
  const JobCard({super.key, required this.job});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final saved = app.isSaved(job);
    final when = job.posted == null ? '' : relativeDate(job.posted!, app.lang);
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
                Text(job.title,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, height: 1.35),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                Text(job.company,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Wrap(spacing: 10, runSpacing: 2, children: [
                  _meta(context, Icons.place_outlined, job.location),
                  if (job.salary.isNotEmpty) _meta(context, Icons.payments_outlined, job.salary),
                  if (when.isNotEmpty) _meta(context, Icons.schedule, when),
                ]),
                const SizedBox(height: 2),
                Text(context.t('via', {'s': job.source}), style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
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
  const _AlertRow({required this.query});
  final String query;
  @override
  State<_AlertRow> createState() => _AlertRowState();
}

class _AlertRowState extends State<_AlertRow> {
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final on = app.prefs.getBool(alertOnKey) ?? false;
    final saved = app.prefs.getString(alertQueryKey) ?? '';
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
        value: on && saved == widget.query,
        onChanged: (v) async {
          final messenger = ScaffoldMessenger.of(context);
          final denied = context.tr('enable_notif');
          await setJobAlert(app.prefs, on: v, query: widget.query);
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
