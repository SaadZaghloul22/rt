import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme.dart';
import '../data/cv.dart';
import '../l10n/strings.dart';
import '../services/pdf_cv.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class CvScreen extends StatefulWidget {
  const CvScreen({super.key});
  @override
  State<CvScreen> createState() => CvScreenState();
}

class CvScreenState extends State<CvScreen> {
  /// Bumped when content is replaced from outside a field (AI, undo) so the
  /// fields rebuild with the new text.
  int _rev = 0;
  String? _busy;
  List<String> _suggested = const [];
  bool _exporting = false;
  final _skill = TextEditingController();
  final _lang = TextEditingController();

  @override
  void dispose() {
    _skill.dispose();
    _lang.dispose();
    super.dispose();
  }

  AppState get _app => context.read<AppState>();
  Cv get _cv => _app.cv;

  void _changed() => _app.saveCv(notify: false);

  void _refresh() {
    _app.saveCv();
    setState(() => _rev++);
  }

  void _undoable(String message, VoidCallback undo) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text(message),
      action: SnackBarAction(label: context.tr('undo'), onPressed: undo),
    ));
  }

  Future<void> aiSummary() async {
    if (_cv.title.trim().isEmpty && _cv.experience.every((e) => e.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('need_title'))));
      return;
    }
    setState(() => _busy = 'summary');
    final r = await runAi(context, (ai) => ai.summary(_cv));
    if (!mounted) return;
    setState(() => _busy = null);
    if (r == null || r.isEmpty) return;
    final old = _cv.summary;
    _cv.summary = r;
    _refresh();
    _undoable(context.tr('summary'), () {
      _cv.summary = old;
      _refresh();
    });
  }

  Future<void> aiBullets(int i) async {
    final e = _cv.experience[i];
    if (e.role.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('need_role'))));
      return;
    }
    setState(() => _busy = 'exp$i');
    final r = await runAi(context, (ai) => ai.improveBullets(e, _cv.lang, _cv.title));
    if (!mounted) return;
    setState(() => _busy = null);
    if (r == null || r.isEmpty) return;
    final old = [...e.bullets];
    e.bullets = r;
    _refresh();
    _undoable(context.tr('experience'), () {
      e.bullets = old;
      _refresh();
    });
  }

  Future<void> aiSkills() async {
    if (_cv.title.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('need_title'))));
      return;
    }
    setState(() => _busy = 'skills');
    final r = await runAi(context, (ai) => ai.suggestSkills(_cv));
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (r != null) _suggested = r;
    });
  }

  Future<void> translate() async {
    final to = _cv.lang == 'ar' ? 'en' : 'ar';
    setState(() => _busy = 'translate');
    final r = await runAi(context, (ai) => ai.translate(_cv, to));
    if (!mounted) return;
    setState(() => _busy = null);
    if (r == null) return;
    _app.replaceCv(r);
    setState(() {
      _rev++;
      _suggested = const [];
    });
    _undoable(context.tr('translated'), () {
      _app.undoCv();
      setState(() => _rev++);
    });
  }

  Future<void> export() async {
    setState(() => _exporting = true);
    final messenger = ScaffoldMessenger.of(context);
    final err = context.tr('pdf_error');
    try {
      final bytes = await buildCvPdf(
        _cv,
        regular: await rootBundle.load('assets/fonts/Cairo_400Regular.ttf'),
        bold: await rootBundle.load('assets/fonts/Cairo_700Bold.ttf'),
      );
      final dir = await getTemporaryDirectory();
      final safe = _cv.name.trim().isEmpty ? 'CV' : 'CV-${_cv.name.trim().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-')}';
      final file = File('${dir.path}/$safe.pdf');
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'application/pdf')], title: safe));
      await StorePrompts.maybeAskReview();
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(err)));
    }
    if (mounted) setState(() => _exporting = false);
  }

  Future<void> _newCv() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(c.t('new_cv_q')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(c.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(c.t('confirm'))),
        ],
      ),
    );
    if (ok == true && mounted) {
      _app.replaceCv(Cv(lang: _cv.lang, template: _cv.template));
      setState(() {
        _rev++;
        _suggested = const [];
      });
    }
  }

  void _addSkill(String v) {
    final s = v.trim();
    if (s.isEmpty) return;
    if (!_cv.skills.any((x) => x.toLowerCase() == s.toLowerCase())) _cv.skills.add(s);
    _skill.clear();
    _app.saveCv();
    setState(() {});
  }

  void _addLang(String v) {
    final s = v.trim();
    if (s.isEmpty) return;
    _cv.languages.add(s);
    _lang.clear();
    _app.saveCv();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cv = app.cv;
    final scheme = Theme.of(context).colorScheme;
    final dir = cv.lang == 'ar' ? TextDirection.rtl : TextDirection.ltr;
    final p = cv.completeness;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('cv_title')),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'new') _newCv();
            },
            itemBuilder: (c) => [PopupMenuItem(value: 'new', child: Text(c.t('new_cv')))],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(context.t('complete', {'p': '$p'}), style: const TextStyle(fontWeight: FontWeight.w800))),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [ButtonSegment(value: 'ar', label: Text('عربي')), ButtonSegment(value: 'en', label: Text('English'))],
                    selected: {cv.lang},
                    onSelectionChanged: (s) {
                      cv.lang = s.first;
                      _refresh();
                    },
                  ),
                ]),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: p / 100,
                    minHeight: 8,
                    color: p >= 80 ? const Color(0xFF14946B) : AppColors.teal,
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                ),
                if (cv.isEmpty) ...[
                  const SizedBox(height: 10),
                  Text(context.t('cv_empty'), style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5)),
                ],
                const SizedBox(height: 10),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AiButton(
                    compact: true,
                    label: context.t(cv.lang == 'ar' ? 'translate_cv' : 'translate_cv_en'),
                    loading: _busy == 'translate',
                    onPressed: cv.isEmpty ? null : translate,
                  ),
                ),
              ]),
            ),
          ),
          Directionality(
            textDirection: dir,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SectionTitle(context.t('personal')),
              _field('name', context.t('name'), cv.name, (v) => cv.name = v, icon: Icons.person_outline),
              _field('title', context.t('job_title'), cv.title, (v) => cv.title = v, icon: Icons.work_outline),
              _field('email', context.t('email'), cv.email, (v) => cv.email = v,
                  icon: Icons.alternate_email, type: TextInputType.emailAddress, ltr: true),
              _field('phone', context.t('phone'), cv.phone, (v) => cv.phone = v, icon: Icons.phone_outlined, type: TextInputType.phone, ltr: true),
              _field('location', context.t('location'), cv.location, (v) => cv.location = v, icon: Icons.place_outlined),
              SectionTitle(context.t('summary'),
                  trailing: AiButton(
                      key: const Key('ai-summary'),
                      compact: true,
                      label: context.t('ai_write'),
                      loading: _busy == 'summary',
                      onPressed: aiSummary)),
              _field('summary', context.t('summary_hint'), cv.summary, (v) => cv.summary = v, lines: 5),
              SectionTitle(context.t('experience')),
              for (var i = 0; i < cv.experience.length; i++) _experience(i, cv.experience[i]),
              OutlinedButton.icon(
                key: const Key('add-exp'),
                onPressed: () {
                  cv.experience.add(Experience());
                  _refresh();
                },
                icon: const Icon(Icons.add),
                label: Text(context.t('add_exp')),
              ),
              SectionTitle(context.t('education')),
              for (var i = 0; i < cv.education.length; i++) _education(i, cv.education[i]),
              OutlinedButton.icon(
                onPressed: () {
                  cv.education.add(Education());
                  _refresh();
                },
                icon: const Icon(Icons.add),
                label: Text(context.t('add_edu')),
              ),
              SectionTitle(context.t('skills'),
                  trailing: AiButton(compact: true, label: context.t('ai_skills'), loading: _busy == 'skills', onPressed: aiSkills)),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final s in cv.skills)
                  InputChip(
                    label: Text(s),
                    onDeleted: () {
                      cv.skills.remove(s);
                      _app.saveCv();
                      setState(() {});
                    },
                  ),
              ]),
              const SizedBox(height: 8),
              TextField(
                controller: _skill,
                onSubmitted: _addSkill,
                decoration: InputDecoration(
                  hintText: context.t('add_skill'),
                  suffixIcon: IconButton(icon: const Icon(Icons.add), onPressed: () => _addSkill(_skill.text)),
                ),
              ),
              if (_suggested.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(context.t('suggested'), style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final s in _suggested.where((s) => !cv.skills.contains(s)))
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 16, color: AppColors.teal),
                      label: Text(s),
                      onPressed: () => _addSkill(s),
                    ),
                ]),
              ],
              SectionTitle(context.t('languages')),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final s in cv.languages)
                  InputChip(
                    label: Text(s),
                    onDeleted: () {
                      cv.languages.remove(s);
                      _app.saveCv();
                      setState(() {});
                    },
                  ),
              ]),
              const SizedBox(height: 8),
              TextField(
                controller: _lang,
                onSubmitted: _addLang,
                decoration: InputDecoration(
                  hintText: context.t('add_lang'),
                  suffixIcon: IconButton(icon: const Icon(Icons.add), onPressed: () => _addLang(_lang.text)),
                ),
              ),
            ]),
          ),
          SectionTitle(context.t('template')),
          Row(children: [
            for (var t = 0; t < templateCount; t++) ...[
              Expanded(
                child: _TemplateTile(
                  index: t,
                  label: context.t('t$t'),
                  selected: cv.template == t,
                  onTap: () {
                    cv.template = t;
                    _refresh();
                  },
                ),
              ),
              if (t < templateCount - 1) const SizedBox(width: 10),
            ],
          ]),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('export'),
            onPressed: _exporting ? null : export,
            icon: _exporting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
                : const Icon(Icons.picture_as_pdf),
            label: Text(context.t('export')),
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15)),
          ),
        ],
      ),
    );
  }

  Widget _field(String id, String label, String value, void Function(String) set,
      {IconData? icon, int lines = 1, TextInputType? type, bool ltr = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        key: ValueKey('cv-$id-$_rev'),
        initialValue: value,
        minLines: lines,
        maxLines: lines == 1 ? 1 : null,
        keyboardType: lines > 1 ? TextInputType.multiline : type,
        textDirection: ltr ? TextDirection.ltr : null,
        onChanged: (v) {
          set(v);
          _changed();
        },
        decoration: InputDecoration(labelText: lines == 1 ? label : null, hintText: lines > 1 ? label : null, prefixIcon: icon == null ? null : Icon(icon)),
      ),
    );
  }

  Widget _experience(int i, Experience e) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _field('role$i', context.t('role'), e.role, (v) => e.role = v),
            _field('company$i', context.t('company'), e.company, (v) => e.company = v),
            Row(children: [
              Expanded(child: _field('start$i', context.t('start'), e.start, (v) => e.start = v)),
              const SizedBox(width: 8),
              Expanded(child: _field('end$i', context.t('end'), e.end, (v) => e.end = v)),
            ]),
            _field('bullets$i', context.t('bullets'), e.bullets.join('\n'),
                (v) => e.bullets = v.split('\n').map((x) => x.replaceFirst(RegExp(r'^\s*[-•*]\s*'), '')).toList(),
                lines: 4),
            Row(children: [
              AiButton(compact: true, label: context.t('ai_bullets'), loading: _busy == 'exp$i', onPressed: () => aiBullets(i)),
              const Spacer(),
              IconButton(
                tooltip: context.t('remove'),
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  _cv.experience.removeAt(i);
                  _refresh();
                },
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _education(int i, Education e) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Column(children: [
            _field('degree$i', context.t('degree'), e.degree, (v) => e.degree = v),
            _field('school$i', context.t('school'), e.school, (v) => e.school = v),
            Row(children: [
              Expanded(child: _field('year$i', context.t('year'), e.year, (v) => e.year = v)),
              IconButton(
                tooltip: context.t('remove'),
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  _cv.education.removeAt(i);
                  _refresh();
                },
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// A tiny drawn preview of each PDF template.
class _TemplateTile extends StatelessWidget {
  final int index;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _TemplateTile({required this.index, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget bar(double w, Color c, {double h = 5}) => Container(
          width: w,
          height: h,
          margin: const EdgeInsets.only(bottom: 4),
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
        );
    final grey = scheme.outlineVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? AppColors.teal : scheme.outlineVariant, width: selected ? 2.2 : 1),
        ),
        child: Column(children: [
          AspectRatio(
            aspectRatio: .75,
            child: Container(
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: grey)),
              clipBehavior: Clip.antiAlias,
              child: index == 1
                  ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        height: 34,
                        width: double.infinity,
                        color: const Color(0xFF241C78),
                        padding: const EdgeInsetsDirectional.fromSTEB(8, 9, 8, 0),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          bar(50, Colors.white, h: 6),
                          bar(32, const Color(0xFFD5D1FF), h: 4),
                        ]),
                      ),
                      Container(height: 2, color: AppColors.teal),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          bar(26, AppColors.teal, h: 3),
                          for (var k = 0; k < 3; k++) bar(70 - k * 8.0, const Color(0xFFDDDBEA), h: 3),
                          const SizedBox(height: 3),
                          bar(26, AppColors.teal, h: 3),
                          for (var k = 0; k < 4; k++) bar(74 - k * 6.0, const Color(0xFFDDDBEA), h: 3),
                        ]),
                      ),
                    ])
                  : Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        bar(56, const Color(0xFF1B1A2B), h: 7),
                        bar(36, AppColors.navy, h: 4),
                        const SizedBox(height: 4),
                        bar(double.infinity, AppColors.navy, h: 1.5),
                        for (var k = 0; k < 3; k++) bar(70 - k * 8.0, const Color(0xFFDDDBEA), h: 3),
                        const SizedBox(height: 3),
                        bar(double.infinity, AppColors.navy, h: 1.5),
                        for (var k = 0; k < 4; k++) bar(74 - k * 6.0, const Color(0xFFDDDBEA), h: 3),
                      ]),
                    ),
            ),
          ),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (selected) const Icon(Icons.check_circle, size: 16, color: AppColors.teal),
            if (selected) const SizedBox(width: 4),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ]),
      ),
    );
  }
}
