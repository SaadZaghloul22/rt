import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/dictionary.dart';
import '../l10n/strings.dart';
import '../services/ai_service.dart';
import '../services/interpreter.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'settings_screen.dart';

/// Full text of one entry, with favourite, share, copy and (in English) an AI explanation.
class EntryScreen extends StatefulWidget {
  final Entry entry;
  final VoidCallback? onInterpret;
  const EntryScreen({super.key, required this.entry, this.onInterpret});

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  String? _english;
  bool _loadingEn = false;
  String? _enError;

  Entry get e => widget.entry;

  String _shareText(BuildContext context) {
    final book = context.tr(e.source == Source.nabulsi ? 'nabulsi_book' : 'sirin_book');
    return '${e.term}\n\n${e.text}\n\n— $book\n${context.tr('share_footer')}';
  }

  Future<void> _explain() async {
    setState(() {
      _loadingEn = true;
      _enError = null;
    });
    try {
      final t = await context.read<Interpreter>().explainEntry(e);
      if (!mounted) return;
      setState(() => _english = t);
    } on AiException catch (x) {
      if (!mounted) return;
      setState(() => _enError = context.tr(x.busy ? 'ai_busy' : 'ai_failed'));
    } catch (_) {
      if (!mounted) return;
      setState(() => _enError = context.tr('ai_failed'));
    } finally {
      if (mounted) setState(() => _loadingEn = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final dict = context.watch<DictionaryStore>().dict;
    final fav = app.isFavorite(e.ref);
    final related = dict == null
        ? const <Entry>[]
        : dict.inSection(e.section).where((x) => x.id != e.id).take(30).toList();
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(e.term, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            key: const Key('fav-btn'),
            tooltip: context.t(fav ? 'fav_remove' : 'fav_add'),
            icon: Icon(fav ? Icons.star_rounded : Icons.star_border_rounded, color: fav ? Colors.amber.shade700 : null),
            onPressed: () => app.toggleFavorite(e.ref),
          ),
          IconButton(
            tooltip: context.t('copy'),
            icon: const Icon(Icons.copy_rounded),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _shareText(context)));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('copied'))));
            },
          ),
          IconButton(
            tooltip: context.t('share'),
            icon: const Icon(Icons.share_rounded),
            onPressed: () async {
              await SharePlus.instance.share(ShareParams(text: _shareText(context)));
              StorePrompts.maybeAskReview();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Row(children: [
            SourceBadge(e.source),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.t(e.source == Source.nabulsi ? 'nabulsi_book' : 'sirin_book'),
                style: TextStyle(fontSize: 12, color: scheme.onSurface.withValues(alpha: .6)),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: SelectableText(e.text, style: const TextStyle(fontSize: 16.5, height: 1.95)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          NoteBox(context.t('entry_note')),
          if (app.lang == 'en') ...[
            const SizedBox(height: 12),
            if (_english != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_english!, style: const TextStyle(height: 1.6)),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        onPressed: () => reportAi(context, '${e.term}\n\n$_english'),
                        icon: const Icon(Icons.flag_outlined, size: 18),
                        label: Text(context.t('report')),
                      ),
                    ),
                  ]),
                ),
              )
            else
              OutlinedButton.icon(
                key: const Key('explain-en'),
                onPressed: _loadingEn ? null : _explain,
                icon: _loadingEn
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.translate),
                label: Text(context.t('explain_en')),
              ),
            if (_enError != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_enError!)),
          ],
          if (widget.onInterpret != null) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                widget.onInterpret!();
              },
              icon: const Icon(Icons.auto_awesome),
              label: Text(context.t('ask_about', {'t': e.term})),
            ),
          ],
          if (related.isNotEmpty) ...[
            SectionTitle(context.t('related')),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final r in related)
                  ActionChip(
                    label: Text(r.term, maxLines: 1, overflow: TextOverflow.ellipsis),
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => EntryScreen(entry: r, onInterpret: widget.onInterpret)),
                    ),
                  ),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}
