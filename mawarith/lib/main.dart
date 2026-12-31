import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'engine/heirs.dart';
import 'l10n/strings.dart';
import 'screens/calc_screen.dart';
import 'screens/learn_screen.dart';
import 'screens/saved_screen.dart';
import 'screens/settings_screen.dart';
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
  StorePrompts.cardAfter = 1;
  await StorePrompts.init(prefs);
  final country = ui.PlatformDispatcher.instance.locale.countryCode?.toUpperCase();
  Ads.init(const AdIds('ca-app-pub-1982414703735990/3776663597', 'ca-app-pub-1982414703735990/8486753155'));
  runApp(MawarithRoot(
    app: AppState(prefs, defaultLang: guessLang(), defaultSchool: country == 'EG' ? School.egypt : School.saudi),
  ));
}

class MawarithRoot extends StatelessWidget {
  final AppState app;
  final bool checkUpdates;
  const MawarithRoot({super.key, required this.app, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(value: app, child: MawarithApp(checkUpdates: checkUpdates));
}

class MawarithApp extends StatelessWidget {
  final bool checkUpdates;
  const MawarithApp({super.key, this.checkUpdates = true});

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
    final titles = [context.t('app'), context.t('tab_saved'), context.t('learn_title')];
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
        child: IndexedStack(index: tab, children: const [CalcScreen(), SavedScreen(), LearnScreen()]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.balance_outlined), selectedIcon: const Icon(Icons.balance), label: context.t('tab_calc')),
          NavigationDestination(icon: const Icon(Icons.bookmark_border), selectedIcon: const Icon(Icons.bookmark), label: context.t('tab_saved')),
          NavigationDestination(icon: const Icon(Icons.menu_book_outlined), selectedIcon: const Icon(Icons.menu_book), label: context.t('tab_learn')),
        ],
      ),
    );
  }
}
