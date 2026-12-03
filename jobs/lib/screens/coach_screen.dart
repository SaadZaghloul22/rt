import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../services/career_ai.dart';
import '../state/app_state.dart';
import '../widgets/ai_results.dart';
import '../services/letter_export.dart';
import '../widgets/common.dart';

class CoachScreen extends StatefulWidget {
  const CoachScreen({super.key});
  @override
  State<CoachScreen> createState() => CoachScreenState();
}

class CoachScreenState extends State<CoachScreen> {
  final _ad = TextEditingController();
  late final TextEditingController _title;
  String? _busy;
  MatchResult? _match;
  String? _cover;
  List<QA>? _qa;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _title = TextEditingController(text: app.target.isNotEmpty ? app.target : app.cv.title);
  }

  @override
  void dispose() {
    _ad.dispose();
    _title.dispose();
    super.dispose();
  }

  bool _check({bool needCv = true, bool needAd = true}) {
    final app = context.read<AppState>();
    String? msg;
    if (needAd && _ad.text.trim().length < 30) msg = 'need_ad';
    if (needCv && app.cv.title.trim().isEmpty && app.cv.experience.every((e) => e.isEmpty)) msg ??= 'need_cv';
    if (msg != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr(msg))));
    return msg == null;
  }

  Future<void> doMatch() async {
    if (!_check()) return;
    FocusScope.of(context).unfocus();
    final app = context.read<AppState>();
    setState(() => _busy = 'match');
    final r = await runAi(context, (ai) => ai.match(app.cv, _ad.text, app.lang));
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (r != null) _match = r;
    });
  }

  Future<void> doCover() async {
    if (!_check()) return;
    FocusScope.of(context).unfocus();
    final app = context.read<AppState>();
    setState(() => _busy = 'cover');
    final r = await runAi(context, (ai) => ai.coverLetter(app.cv, _ad.text, app.cv.lang));
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (r != null) _cover = r;
    });
  }

  Future<void> doPrep() async {
    if (_title.text.trim().isEmpty) {
      final app = context.read<AppState>();
      _title.text = app.target.isNotEmpty ? app.target : app.cv.title;
    }
    final title = _title.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('need_target'))));
      return;
    }
    FocusScope.of(context).unfocus();
    final app = context.read<AppState>();
    setState(() => _busy = 'prep');
    final r = await runAi(context, (ai) => ai.interview(title, app.lang, jobText: _ad.text));
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (r != null) _qa = r;
    });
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
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(context.t('coach_title'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(context.t('coach_sub'), style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5)),
            const SizedBox(height: 12),
            TextField(
              key: const Key('ad'),
              controller: _ad,
              minLines: 5,
              maxLines: 10,
              decoration: InputDecoration(
                hintText: context.t('paste_ad'),
                suffixIcon: IconButton(
                  tooltip: context.t('paste'),
                  icon: const Icon(Icons.content_paste),
                  onPressed: () async {
                    final d = await Clipboard.getData(Clipboard.kTextPlain);
                    if (d?.text != null) setState(() => _ad.text = d!.text!);
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: AiButton(compact: true, label: context.t('match'), loading: _busy == 'match', onPressed: doMatch)),
              const SizedBox(width: 10),
              Expanded(child: AiButton(compact: true, label: context.t('cover'), loading: _busy == 'cover', onPressed: doCover)),
            ]),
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
            SectionTitle(context.t('interview_title')),
            TextField(
              key: const Key('prep-title'),
              controller: _title,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => doPrep(),
              decoration: InputDecoration(labelText: context.t('interview_for'), prefixIcon: const Icon(Icons.record_voice_over_outlined)),
            ),
            const SizedBox(height: 12),
            AiButton(label: context.t('start_prep'), loading: _busy == 'prep', onPressed: doPrep),
            if (_qa != null) ...[const SizedBox(height: 12), QaView(items: _qa!)],
          ],
        ),
      ),
    );
  }
}
