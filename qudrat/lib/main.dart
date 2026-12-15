import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'l10n/strings.dart';
import 'screens/home_screen.dart';
import 'screens/mistakes_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/stats_screen.dart';
import 'services/reminder.dart';
import 'services/store_prompts.dart';
import 'state/app_state.dart';
import 'ads/ads.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// Arabic unless the phone is set to another language.
String guessLang() => ui.PlatformDispatcher.instance.locale.languageCode == 'ar' ? 'ar' : 'en';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  await StorePrompts.init(prefs);
  final app = AppState(prefs, defaultLang: guessLang());
  Ads.init(const AdIds('ca-app-pub-1982414703735990/5873353057', 'ca-app-pub-1982414703735990/1934108040'));
  runApp(QudratRoot(app: app));
  // Re-arm the reminder (time zone or texts may have changed).
  if (app.reminderOn) {
    Reminder.schedule(
      hour: app.reminderHour,
      minute: app.reminderMinute,
      title: tx(app.lang, 'reminder_title'),
      body: tx(app.lang, 'reminder_body', {'g': '${app.dailyGoal}'}),
    ).catchError((_) {});
  }
}

class QudratRoot extends StatelessWidget {
  final AppState app;
  final bool checkUpdates;
  const QudratRoot({super.key, required this.app, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(value: app, child: QudratApp(checkUpdates: checkUpdates));
}

class QudratApp extends StatelessWidget {
  final bool checkUpdates;
  const QudratApp({super.key, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) {
    final lang = context.select<AppState, String>((s) => s.lang);
    final mode = context.select<AppState, int>((s) => s.themeMode);
    return MaterialApp(
      navigatorObservers: [Ads.observer],
      builder: (context, child) => AdsFrame(child: child!),
      title: tx(lang, 'app'),
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][mode.clamp(0, 2)],
      locale: Locale(lang),
      supportedLocales: const [Locale('ar'), Locale('en')],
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
      if (!mounted) return;
      if (widget.checkUpdates) {
        final lang = context.read<AppState>().lang;
        StorePrompts.checkUpdate(messengerKey, readyText: tx(lang, 'update_ready'), restartText: tx(lang, 'restart'));
      }
    });
  }

  void go(int i) {
    messengerKey.currentState?.hideCurrentSnackBar();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final titles = [context.t('app'), context.t('tab_mistakes'), context.t('tab_stats')];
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
        child: IndexedStack(index: tab, children: const [HomeScreen(), MistakesScreen(), StatsScreen()]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.school_outlined), selectedIcon: const Icon(Icons.school), label: context.t('tab_home')),
          NavigationDestination(
            icon: Badge(isLabelVisible: context.watch<AppState>().mistakes.isNotEmpty, smallSize: 8, child: const Icon(Icons.error_outline)),
            selectedIcon: const Icon(Icons.error),
            label: context.t('tab_mistakes'),
          ),
          NavigationDestination(icon: const Icon(Icons.insights_outlined), selectedIcon: const Icon(Icons.insights), label: context.t('tab_stats')),
        ],
      ),
    );
  }
}
