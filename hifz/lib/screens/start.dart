import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ear/ear.dart';
import '../ear/model_store.dart';
import '../l10n/strings.dart';
import '../quran/quran.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'recital_screen.dart';

bool _starting = false;

/// Makes sure the listening file and the microphone are there, then opens the recitation.
Future<void> startRecital(BuildContext context, Range range) async {
  if (_starting) return; // a second tap while the screen opens
  _starting = true;
  final app = context.read<AppState>(), nav = Navigator.of(context);
  try {
    final ok = app.model.ready && await app.ear.allowed();
    if (!ok && await nav.push<bool>(MaterialPageRoute(builder: (_) => const PrepareScreen())) != true) return;
  } finally {
    _starting = false;
  }
  await nav.push<void>(MaterialPageRoute(builder: (_) => RecitalScreen(range: range)));
}

/// The two things the app needs once: the listening file and the microphone.
class PrepareScreen extends StatefulWidget {
  const PrepareScreen({super.key});
  @override
  State<PrepareScreen> createState() => _PrepareScreenState();
}

class _PrepareScreenState extends State<PrepareScreen> with WidgetsBindingObserver {
  late final AppState app = context.read<AppState>();
  bool _never = false, _left = false;

  void _leave() {
    if (_left || !mounted) return;
    _left = true;
    Navigator.of(context).pop(true);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    app.model.addListener(_look);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    app.model.removeListener(_look);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _look(); // back from the phone's settings
  }

  Future<void> _look() async {
    if (!app.model.ready) return;
    if (await app.ear.allowed()) _leave();
  }

  Future<void> _ask() async {
    final a = await app.ear.ask();
    if (!mounted) return;
    if (a == MicAnswer.yes) return _leave();
    setState(() => _never = a == MicAnswer.never);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context), s = t.colorScheme;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Measure(
          child: ListenableBuilder(
            listenable: app.model,
            builder: (context, _) {
              final m = app.model, mb = (m.total / 1048576).round();
              final file = !m.ready;
              return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
                Align(alignment: AlignmentDirectional.centerStart, child: Icon(file ? Icons.hearing_rounded : Icons.mic_none_rounded, size: 44, color: s.primary)),
                const SizedBox(height: 16),
                Text(context.t(file ? 'file_title' : 'mic_title'), style: t.textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(file ? context.t('file_body', {'mb': mb}) : context.t(_never ? 'mic_never' : 'mic_body'), style: t.textTheme.bodyLarge),
                const SizedBox(height: 20),
                if (file) ..._fileSteps(context, m) else
                  FilledButton(
                    key: const Key('mic-ask'),
                    onPressed: _never ? app.ear.openSettings : _ask,
                    child: Text(context.t(_never ? 'mic_settings' : 'mic_ask')),
                  ),
                if (file) ...[const SizedBox(height: 18), Text(context.t('voice_note'), style: t.textTheme.bodySmall)],
              ]);
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _fileSteps(BuildContext context, ModelStore m) {
    final t = Theme.of(context);
    if (m.busy) {
      return [
        Fill(m.progress, height: 10),
        const SizedBox(height: 8),
        Text(m.checking ? context.t('file_check') : context.t('file_go', {'p': (m.progress * 100).floor()}), style: t.textTheme.bodyMedium),
        const SizedBox(height: 12),
        if (!m.checking) OutlinedButton(onPressed: m.cancel, child: Text(context.t('file_stop'))),
      ];
    }
    return [
      if (m.progress > 0) ...[Fill(m.progress, height: 10), const SizedBox(height: 12)],
      if (m.problem != null) ...[
        Text(context.t('file_${m.problem}'), style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.error)),
        const SizedBox(height: 12),
      ],
      FilledButton(key: const Key('file-get'), onPressed: m.fetch, child: Text(context.t(m.progress > 0 ? 'file_more' : 'file_get'))),
    ];
  }
}
