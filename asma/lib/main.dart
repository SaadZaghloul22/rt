import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'data/names.dart';
import 'l10n/strings.dart';
import 'screens/favorites_screen.dart';
import 'screens/names_screen.dart';
import 'screens/quiz_screen.dart';
import 'screens/settings_screen.dart';
import 'services/store_prompts.dart';
import 'state/app_state.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// The phone language when the app has it, else English.
String guessLang() {
  final l = ui.PlatformDispatcher.instance.locale.languageCode;
  if (l == 'ms') return 'id';
  return appLangs.contains(l) ? l : 'en';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  final names = await loadNames();
  await StorePrompts.init(prefs);
  final app = AppState(prefs, names, defaultLang: guessLang());
  runApp(AsmaRoot(app: app));
  // one-shot notifications: keep the next 30 days armed
  if (app.reminderOn) armReminder(app).catchError((_) {});
}

class AsmaRoot extends StatelessWidget {
  final AppState app;
  final bool checkUpdates;
  const AsmaRoot({super.key, required this.app, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(value: app, child: AsmaApp(checkUpdates: checkUpdates));
}

class AsmaApp extends StatelessWidget {
  final bool checkUpdates;
  const AsmaApp({super.key, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) {
    final lang = context.select<AppState, String>((s) => s.lang);
    final mode = context.select<AppState, int>((s) => s.themeMode);
    return MaterialApp(
      title: tx(lang, 'app'),
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][mode.clamp(0, 2)],
      locale: Locale(lang),
      supportedLocales: [for (final l in appLangs) Locale(l)],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: HomeShell(checkUpdates: checkUpdates),
    );
  }
}

class HomeShell extends StatefulWidget {
  final bool checkUpdates;
  const HomeShell({super.key, this.checkUpdates = true});

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.checkUpdates) return;
      final lang = context.read<AppState>().lang;
      StorePrompts.checkUpdate(messengerKey, readyText: tx(lang, 'update_ready'), restartText: tx(lang, 'restart'));
    });
  }

  void go(int i) {
    messengerKey.currentState?.hideCurrentSnackBar();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final titles = [context.t('app'), context.t('tab_quiz'), context.t('tab_fav')];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[tab]),
        actions: [
          IconButton(
            key: const Key('settings-btn'),
            tooltip: context.t('settings'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: IndexedStack(index: tab, children: const [NamesScreen(), QuizScreen(), FavoritesScreen()]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.auto_awesome_outlined), selectedIcon: const Icon(Icons.auto_awesome), label: context.t('tab_names')),
          NavigationDestination(icon: const Icon(Icons.quiz_outlined), selectedIcon: const Icon(Icons.quiz), label: context.t('tab_quiz')),
          NavigationDestination(icon: const Icon(Icons.favorite_border), selectedIcon: const Icon(Icons.favorite), label: context.t('tab_fav')),
        ],
      ),
    );
  }
}
