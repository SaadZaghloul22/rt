import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ear/ear.dart';
import '../l10n/strings.dart';
import '../quran/quran.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'drill_screen.dart';
import 'find_screen.dart';
import 'quiz_screen.dart';
import 'recital_screen.dart';

bool _starting = false;

/// Makes sure the microphone is allowed, then opens the screen that listens.
Future<void> _listen(BuildContext context, Widget Function() screen) async {
  if (_starting) return; // a second tap while the screen opens
  _starting = true;
  final app = context.read<AppState>(), nav = Navigator.of(context);
  try {
    if (!await app.ear.allowed() && await nav.push<bool>(MaterialPageRoute(builder: (_) => const PrepareScreen())) != true) return;
  } finally {
    _starting = false;
  }
  messengerKey.currentState?.clearSnackBars(); // nothing may lie on the buttons
  await nav.push<void>(MaterialPageRoute(builder: (_) => screen()));
}

Future<void> startRecital(BuildContext context, Range range) => _listen(context, () => RecitalScreen(range: range));
Future<void> startDrill(BuildContext context, Range range) => _listen(context, () => DrillScreen(range: range));
Future<void> startQuiz(BuildContext context, List<Range> scope, int count) => _listen(context, () => QuizScreen(scope: scope, count: count));
Future<void> startFind(BuildContext context) => _listen(context, () => const FindScreen());

/// The one thing the app needs once: the microphone.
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
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Future<void> didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.resumed && await app.ear.allowed()) _leave(); // back from the phone's settings
  }

  Future<void> _ask() async {
    final a = await app.ear.ask();
    if (!mounted) return;
    if (a == MicAnswer.yes) return _leave();
    setState(() => _never = a == MicAnswer.never);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Measure(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
            Align(alignment: AlignmentDirectional.centerStart, child: Icon(Icons.mic_none_rounded, size: 44, color: t.colorScheme.primary)),
            const SizedBox(height: 16),
            Text(context.t('mic_title'), style: t.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(context.t(_never ? 'mic_never' : 'mic_body'), style: t.textTheme.bodyLarge),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('mic-ask'),
              onPressed: _never ? app.ear.openSettings : _ask,
              child: Text(context.t(_never ? 'mic_settings' : 'mic_ask')),
            ),
          ]),
        ),
      ),
    );
  }
}
