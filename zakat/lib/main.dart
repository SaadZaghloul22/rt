import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'data/countries.dart';
import 'l10n/strings.dart';
import 'screens/calc_screen.dart';
import 'screens/fitr_screen.dart';
import 'screens/history_screen.dart';
import 'screens/learn_screen.dart';
import 'screens/settings_screen.dart';
import 'services/reminder.dart';
import 'services/store_prompts.dart';
import 'state/app_state.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// The phone language when the app has it, else English (Arabic phones get Arabic).
String guessLang() {
  final l = ui.PlatformDispatcher.instance.locale.languageCode;
  if (l == 'ms') return 'id';
  return appLangs.contains(l) ? l : 'en';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  for (final l in appLangs) {
    await initializeDateFormatting(l);
  }
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  await StorePrompts.init(prefs);
  final cc = ui.PlatformDispatcher.instance.locale.countryCode?.toUpperCase();
  final app = AppState(prefs, defaultLang: guessLang(), defaultCountry: hasCountry(cc) ? cc : null);
  runApp(ZakatRoot(app: app));
  app.refreshPrices();
  if (app.reminderOn) {
    // one-shot: re-armed on each start for the next hijri occurrence
    Reminder.schedule(
      month: app.remMonth,
      day: app.remDay,
      title: tx(app.lang, 'rem_title'),
      body: tx(app.lang, 'rem_body'),
      channel: tx(app.lang, 'rem_channel'),
    ).catchError((_) {});
  }
}

class ZakatRoot extends StatelessWidget {
  final AppState app;
  final bool checkUpdates;
  const ZakatRoot({super.key, required this.app, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(value: app, child: ZakatApp(checkUpdates: checkUpdates));
}

class ZakatApp extends StatelessWidget {
  final bool checkUpdates;
  const ZakatApp({super.key, this.checkUpdates = true});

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
    final titles = [context.t('app'), context.t('tab_fitr'), context.t('tab_history'), context.t('tab_learn')];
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
        child: IndexedStack(index: tab, children: const [CalcScreen(), FitrScreen(), HistoryScreen(), LearnScreen()]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.calculate_outlined), selectedIcon: const Icon(Icons.calculate), label: context.t('tab_calc')),
          NavigationDestination(icon: const Icon(Icons.rice_bowl_outlined), selectedIcon: const Icon(Icons.rice_bowl), label: context.t('tab_fitr')),
          NavigationDestination(icon: const Icon(Icons.history), selectedIcon: const Icon(Icons.history), label: context.t('tab_history')),
          NavigationDestination(icon: const Icon(Icons.menu_book_outlined), selectedIcon: const Icon(Icons.menu_book), label: context.t('tab_learn')),
        ],
      ),
    );
  }
}
