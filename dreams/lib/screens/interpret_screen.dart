import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/arabic.dart';
import '../core/theme.dart';
import '../data/dictionary.dart';
import '../l10n/strings.dart';
import '../services/ai_service.dart';
import '../services/interpreter.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/reading_view.dart';

/// Write a dream, pick who dreamt it, get the symbols from the books and an AI
/// reading built on them. Every dream is saved to the journal.
class InterpretScreen extends StatefulWidget {
  /// Opens an existing journal record instead of an empty form.
  final DreamRecord? record;
  const InterpretScreen({super.key, this.record});

  @override
  State<InterpretScreen> createState() => InterpretScreenState();
}

class InterpretScreenState extends State<InterpretScreen> {
  final _ctl = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false;
  List<Entry>? _symbols;
  DreamReading? _reading;
  String? _errorKey;
  int? _recordId;
  DateTime? _recordAt;
  String _dreamUsed = '';

  @override
  void initState() {
    super.initState();
    final r = widget.record;
    if (r != null) {
      _ctl.text = r.text;
      _recordId = r.id;
      _recordAt = r.at;
      _reading = r.reading;
      _dreamUsed = r.text;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _symbols = resolveRefs(context, r.symbols));
      });
    }
  }

  @override
  void dispose() {
    _ctl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Clears the form for a new dream (used by the tab's "new dream" action).
  void reset() {
    setState(() {
      _ctl.clear();
      _symbols = null;
      _reading = null;
      _errorKey = null;
      _recordId = null;
      _recordAt = null;
      _dreamUsed = '';
    });
  }

  Future<void> _interpret() async {
    final text = _ctl.text.trim();
    if (Ar.words(text).length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('need_dream'))));
      return;
    }
    FocusScope.of(context).unfocus();
    final dict = context.read<DictionaryStore>().dict;
    final app = context.read<AppState>();
    final interpreter = context.read<Interpreter>();
    final symbols = dict?.symbolsIn(text) ?? const <Entry>[];
    final id = _recordId != null && text == _dreamUsed ? _recordId! : DateTime.now().millisecondsSinceEpoch;
    final at = id == _recordId ? (_recordAt ?? DateTime.now()) : DateTime.now();
    setState(() {
      _busy = true;
      _symbols = symbols;
      _reading = null;
      _errorKey = null;
      _recordId = id;
      _recordAt = at;
      _dreamUsed = text;
    });
    DreamReading? reading;
    String? err;
    try {
      reading = await interpreter.interpret(
        dream: text,
        symbols: symbols,
        gender: app.profile.gender,
        status: app.profile.status,
        lang: app.lang,
      );
    } on AiException catch (e) {
      err = e.offline ? 'ai_offline' : (e.busy ? 'ai_busy' : 'ai_failed');
    } catch (_) {
      err = 'ai_failed';
    }
    app.saveDream(DreamRecord(id: id, at: at, text: text, symbols: [for (final s in symbols) s.ref], reading: reading));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _reading = reading;
      _errorKey = err;
    });
    if (reading != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('saved_journal'))));
      StorePrompts.maybeAskReview();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent.clamp(0, 420).toDouble(),
            duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = app.profile;
    final scheme = Theme.of(context).colorScheme;
    final body = ListView(
      key: const Key('interpret-list'),
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(context.t('interpret_sub'), style: TextStyle(color: scheme.onSurface.withValues(alpha: .7), height: 1.6)),
        const SizedBox(height: 12),
        TextField(
          key: const Key('dream-field'),
          controller: _ctl,
          minLines: 5,
          maxLines: 12,
          maxLength: Interpreter.maxDream,
          textInputAction: TextInputAction.newline,
          decoration: InputDecoration(hintText: context.t('dream_hint')),
        ),
        Text(context.t('about_you'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final g in ['m', 'f'])
            ChoiceChip(
              label: Text(context.t(g == 'm' ? 'man' : 'woman')),
              selected: p.gender == g,
              onSelected: (on) => app.setProfile(Profile(
                gender: on ? g : '',
                status: (on && g == 'm' && p.status == 'pregnant') ? '' : p.status,
              )),
            ),
          const SizedBox(width: 4),
          for (final s in ['single', 'married', if (p.gender != 'm') 'pregnant'])
            ChoiceChip(
              label: Text(context.t(s)),
              selected: p.status == s,
              onSelected: (on) => app.setProfile(Profile(gender: p.gender, status: on ? s : '')),
            ),
        ]),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('interpret-btn'),
          onPressed: _busy ? null : _interpret,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : const Icon(Icons.auto_awesome),
          label: Text(context.t('interpret_btn'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 8),
        Text(context.t('privacy_ai'), style: TextStyle(fontSize: 11.5, color: scheme.onSurface.withValues(alpha: .55))),
        if (_symbols != null) ...[
          const SizedBox(height: 18),
          FoundSymbols(symbols: _symbols!),
        ],
        if (_busy) ...[
          const SizedBox(height: 18),
          Row(children: [
            const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.gold)),
            const SizedBox(width: 10),
            Expanded(child: Text(context.t('working'))),
          ]),
          const SizedBox(height: 12),
          const SkeletonList(count: 3),
        ],
        if (_reading != null) ...[
          const SizedBox(height: 16),
          ReadingCard(reading: _reading!, dream: _dreamUsed),
        ] else if (_errorKey != null) ...[
          const SizedBox(height: 16),
          NoteBox(context.t(_errorKey!), icon: Icons.wifi_off_rounded, color: AppColors.warn),
          const SizedBox(height: 10),
          if (_symbols != null && _symbols!.isNotEmpty) BookPassages(symbols: _symbols!, dream: _dreamUsed),
          OutlinedButton.icon(onPressed: _interpret, icon: const Icon(Icons.refresh), label: Text(context.t('retry'))),
        ],
      ],
    );
    if (widget.record == null) return body;
    return Scaffold(appBar: AppBar(title: Text(context.t('interpret_title'))), body: body);
  }
}
