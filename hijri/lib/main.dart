import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'l10n/strings.dart';
import 'screens/age_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/convert_screen.dart';
import 'screens/events_screen.dart';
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
  for (final l in appLangs) {
    await initializeDateFormatting(l);
  }
  final prefs = await SharedPreferences.getInstance();
  await StorePrompts.init(prefs);
  runApp(HijriRoot(app: AppState(prefs, defaultLang: guessLang())));
}

class HijriRoot extends StatelessWidget {
  final AppState app;
  final bool checkUpdates;
  const HijriRoot({super.key, required this.app, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(value: app, child: HijriApp(checkUpdates: checkUpdates));
}

class HijriApp extends StatelessWidget {
  final bool checkUpdates;
  const HijriApp({super.key, this.checkUpdates = true});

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
    final titles = [context.t('app'), context.t('tab_age'), context.t('tab_calendar'), context.t('tab_events')];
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
        child: IndexedStack(index: tab, children: const [ConvertScreen(), AgeScreen(), CalendarScreen(), EventsScreen()]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.swap_horiz), selectedIcon: const Icon(Icons.swap_horiz), label: context.t('tab_convert')),
          NavigationDestination(icon: const Icon(Icons.cake_outlined), selectedIcon: const Icon(Icons.cake), label: context.t('tab_age')),
          NavigationDestination(icon: const Icon(Icons.calendar_month_outlined), selectedIcon: const Icon(Icons.calendar_month), label: context.t('tab_calendar')),
          NavigationDestination(icon: const Icon(Icons.event_outlined), selectedIcon: const Icon(Icons.event), label: context.t('tab_events')),
        ],
      ),
    );
  }
}
