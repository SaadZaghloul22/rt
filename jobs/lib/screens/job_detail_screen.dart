import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/job.dart';
import '../data/terms.dart';
import '../l10n/strings.dart';
import '../services/career_ai.dart';
import '../state/app_state.dart';
import '../services/letter_export.dart';
import '../services/world_jobs.dart';
import '../widgets/common.dart';
import '../widgets/ai_results.dart';
import 'jobs_screen.dart';

class JobDetailScreen extends StatefulWidget {
  final Job job;
  const JobDetailScreen({super.key, required this.job});
  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

enum _Act { digest, match, cover, prep }

class _JobDetailScreenState extends State<JobDetailScreen> {
  _Act? _loading;
  String? _digest;
  MatchResult? _match;
  String? _cover;
  List<QA>? _qa;
  final _scroll = ScrollController();

  /// The job with its description once loaded (world jobs load it on open).
  late Job _job = widget.job;
  Future<void>? _descLoad;
  bool _descFailed = false;

  @override
  void initState() {
    super.initState();
    if (_job.isWorld && _job.description.isEmpty) _descLoad = _loadDescription();
  }

  Future<void> _loadDescription() async {
    final text = await context.read<WorldJobsService>().description(_job);
    if (!mounted) return;
    setState(() {
      if (text.isNotEmpty) {
        _job = _job.copyWith(description: text);
        // keep the saved copy complete
        final app = context.read<AppState>();
        if (app.isSaved(_job)) app.updateSaved(_job);
      } else {
        _descFailed = true;
      }
      _descLoad = null;
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String get _text => CareerAi.jobText(_job);

  bool _cvReady(AppState app) => app.cv.title.trim().isNotEmpty || app.cv.experience.any((e) => !e.isEmpty);

  Future<void> _run(_Act act) async {
    final app = context.read<AppState>();
    if ((act == _Act.match || act == _Act.cover) && !_cvReady(app)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('need_cv'))));
      return;
    }
    setState(() => _loading = act);
    if (_descLoad != null) await _descLoad;
    if (!mounted) return;
    switch (act) {
      case _Act.digest:
        final r = await runAi(context, (ai) => ai.digest(_text, app.lang));
        if (r != null) _digest = r;
      case _Act.match:
        final r = await runAi(context, (ai) => ai.match(app.cv, _text, app.lang));
        if (r != null) _match = r;
      case _Act.cover:
        final r = await runAi(context, (ai) => ai.coverLetter(app.cv, _text, app.cv.lang));
        if (r != null) _cover = r;
      case _Act.prep:
        final r = await runAi(context, (ai) => ai.interview(_job.title, app.lang, jobText: _text));
        if (r != null) _qa = r;
    }
    if (!mounted) return;
    setState(() => _loading = null);
  }

  Future<void> _letterPdf(String text) async {
    final messenger = ScaffoldMessenger.of(context);
    final err = context.tr('pdf_error');
    try {
      await shareLetterPdf(context.read<AppState>().cv, text);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = _job;
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final saved = app.isSaved(job);
    final desc = job.plainDescription;
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: context.t('share'),
            icon: const Icon(Icons.share_outlined),
            onPressed: () => SharePlus.instance.share(ShareParams(text: '${job.title} — ${job.company}\n${job.url}')),
          ),
          IconButton(
            tooltip: context.t(saved ? 'unsave' : 'save'),
            icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, color: saved ? scheme.secondary : null),
            onPressed: () => app.toggleSaved(job),
          ),
        ],
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CompanyBadge(name: job.company, size: 54),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(job.title, textDirection: textDir(job.title), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.35)),
                Text(job.company, textDirection: textDir(job.company), style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (placeOf(job, app.lang).isNotEmpty) _pill(context, Icons.place_outlined, placeOf(job, app.lang)),
            if (job.isWorld && typeName(job.type, app.lang).isNotEmpty) _pill(context, Icons.badge_outlined, typeName(job.type, app.lang)),
            if (!job.isWorld && job.type.isNotEmpty) _pill(context, Icons.badge_outlined, job.type),
            if (job.isWorld && categoryName(job.category, app.lang).isNotEmpty) _pill(context, Icons.category_outlined, categoryName(job.category, app.lang)),
            if (job.salary.isNotEmpty) _pill(context, Icons.payments_outlined, job.salary),
            if (job.posted != null) _pill(context, Icons.schedule, context.t('posted', {'d': relativeDate(job.posted!, app.lang)})),
          ]),
          const SizedBox(height: 14),
          FilledButton.icon(
            key: const Key('apply'),
            onPressed: () => openLink(job.applyUrl),
            icon: const Icon(Icons.open_in_new),
            label: Text(context.t('apply')),
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
          ),
          const SizedBox(height: 6),
          Text(context.t('apply_note'), textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant, height: 1.5)),
          Center(
            child: TextButton(
              onPressed: () => openLink(job.isWorld ? job.url : job.sourceUrl),
              child: Text(
                  job.isSite
                      ? context.t('site_page')
                      : context.t('via', {'s': job.isWorld ? sourceName(job.source, app.lang) : job.source}),
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            ),
          ),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            AiButton(compact: true, label: context.t('match'), loading: _loading == _Act.match, onPressed: () => _run(_Act.match)),
            AiButton(compact: true, label: context.t('cover'), loading: _loading == _Act.cover, onPressed: () => _run(_Act.cover)),
            AiButton(compact: true, label: context.t('prep'), loading: _loading == _Act.prep, onPressed: () => _run(_Act.prep)),
            if (app.lang == 'ar')
              AiButton(compact: true, label: context.t('translate_desc'), loading: _loading == _Act.digest, onPressed: () => _run(_Act.digest)),
          ]),
          if (_digest != null) ...[SectionTitle(context.t('translate_desc')), AiOutput(text: _digest!)],
          if (_match != null) ...[SectionTitle(context.t('match')), MatchView(result: _match!)],
          if (_cover != null) ...[
              SectionTitle(context.t('cover')),
              AiOutput(text: _cover!, actions: [
                TextButton.icon(
                  key: const Key('cover-pdf'),
                  onPressed: () => _letterPdf(_cover!),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const Text('PDF'),
                ),
              ]),
            ],
          if (_qa != null) ...[SectionTitle(context.t('prep')), QaView(items: _qa!)],
          SectionTitle(context.t('description')),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _descLoad != null
                  ? const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
                  : SelectableText(desc.isEmpty ? (_descFailed ? context.t('desc_error') : '—') : desc,
                      key: const Key('job-desc'),
                      textDirection: desc.isEmpty ? null : textDir(desc.substring(0, desc.length.clamp(0, 300))),
                      style: const TextStyle(fontSize: 14, height: 1.65)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(BuildContext context, IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: Text(text, style: const TextStyle(fontSize: 12.5), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ]),
      );
}
