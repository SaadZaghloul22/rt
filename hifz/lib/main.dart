import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'ear/ear.dart';
import 'l10n/strings.dart';
import 'quran/quran.dart';
import 'screens/recite_tab.dart';
import 'screens/review_tab.dart';
import 'screens/settings_screen.dart';
import 'screens/slips_tab.dart';
import 'services/store_prompts.dart';
import 'state/app_state.dart';
import 'state/memory.dart';
import 'widgets/common.dart';

/// Arabic for every phone whose first language is Arabic, else English.
String guessLang() => ui.PlatformDispatcher.instance.locale.languageCode == 'ar' ? 'ar' : 'en';

Future<List<String>> loadVocab() async => List<String>.from(jsonDecode(await rootBundle.loadString('assets/data/vocab.json')) as List);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  _licenses();
  final prefs = await SharedPreferences.getInstance(), dir = await getApplicationSupportDirectory();
  await StorePrompts.init(prefs);
  final app = AppState(
    prefs: prefs,
    quran: await Quran.load(),
    memory: await Memory.open(File('${dir.path}/memory.json')),
    ear: PhoneEar(),
    vocab: await loadVocab(),
    defaultLang: guessLang(),
  );
  runApp(RecallRoot(app: app));
  // version 1.0 downloaded the listening file; now it is part of the app
  for (final f in ['ear-1.onnx', 'ear-1.part']) {
    File('${dir.path}/$f').delete().then((_) {}, onError: (_) {});
  }
  if (app.reminderOn) armReminder(app).catchError((_) {}); // one-shot notifications: keep the next days armed
}

void _licenses() => LicenseRegistry.addLicense(() async* {
      for (final (name, file) in [
        ('Tanzil Quran Text', 'assets/data/TANZIL-NOTICE.txt'),
        ('Amiri Quran', 'assets/fonts/amiriquran-OFL.txt'),
        ('IBM Plex Sans Arabic', 'assets/fonts/ibmplexsansarabic-OFL.txt'),
        ('Tilawi FastConformer', 'assets/data/MODEL-NOTICE.txt'),
      ]) {
        yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString(file));
      }
    });

class RecallRoot extends StatelessWidget {
  const RecallRoot({super.key, required this.app, this.checkUpdates = true});
  final AppState app;
  final bool checkUpdates;
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
        value: app,
        child: Builder(builder: (context) {
          final lang = context.select<AppState, String>((s) => s.lang), mode = context.select<AppState, int>((s) => s.themeMode);
          return MaterialApp(
            title: tx(lang, 'app'),
            debugShowCheckedModeBanner: false,
            scaffoldMessengerKey: messengerKey,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][mode],
            locale: Locale(lang),
            supportedLocales: [for (final l in appLangs) Locale(l)],
            localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
            home: HomeShell(checkUpdates: checkUpdates),
          );
        }),
      );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.checkUpdates = true});
  final bool checkUpdates;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.checkUpdates) return;
      final lang = context.read<AppState>().lang;
      StorePrompts.checkUpdate(messengerKey, readyText: tx(lang, 'update_ready'), restartText: tx(lang, 'restart'));
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), due = app.memory.due(app.quran, app.today).length;
    final color = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t(const ['app', 'tab_review', 'tab_slips'][_tab])),
        actions: [
          IconButton(
            key: const Key('settings'),
            tooltip: context.t('settings'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen())),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(top: false, bottom: false, child: IndexedStack(index: _tab, children: const [ReciteTab(), ReviewTab(), SlipsTab()])),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() => _tab = i);
        },
        destinations: [
          NavigationDestination(icon: const Icon(Icons.mic_none_rounded), selectedIcon: const Icon(Icons.mic_rounded), label: context.t('tab_recite')),
          NavigationDestination(
            icon: Badge(isLabelVisible: due > 0, backgroundColor: color.primary, textColor: color.onPrimary, label: Text('$due'), child: const Icon(Icons.event_repeat_outlined)),
            selectedIcon: Badge(isLabelVisible: due > 0, backgroundColor: color.primary, textColor: color.onPrimary, label: Text('$due'), child: const Icon(Icons.event_repeat_rounded)),
            label: context.t('tab_review'),
          ),
          NavigationDestination(icon: const Icon(Icons.edit_note_outlined), selectedIcon: const Icon(Icons.edit_note_rounded), label: context.t('tab_slips')),
        ],
      ),
    );
  }
}
