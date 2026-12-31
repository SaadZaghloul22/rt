import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'data/names.dart';
import 'l10n/strings.dart';
import 'screens/browse_screen.dart';
import 'screens/favorites_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/suggest_screen.dart';
import 'services/ai_service.dart';
import 'services/name_ai.dart';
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
  StorePrompts.cardAfter = 3;
  await StorePrompts.init(prefs);
  Ads.init(const AdIds('ca-app-pub-1982414703735990/4463747666', 'ca-app-pub-1982414703735990/5681781369'));
  runApp(NamesRoot(
    app: AppState(prefs, defaultLang: guessLang()),
    names: NamesStore(),
    ai: NameAi(PollinationsBackend()),
  ));
}

/// Providers; tests pass ready names and a fake AI.
class NamesRoot extends StatelessWidget {
  final AppState app;
  final NamesStore names;
  final NameAi ai;
  final bool checkUpdates;
  const NamesRoot({super.key, required this.app, required this.names, required this.ai, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: app),
          ChangeNotifierProvider.value(value: names),
          Provider.value(value: ai),
        ],
        child: NamesApp(checkUpdates: checkUpdates),
      );
}

class NamesApp extends StatelessWidget {
  final bool checkUpdates;
  const NamesApp({super.key, this.checkUpdates = true});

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
      context.read<NamesStore>().load(DefaultAssetBundle.of(context));
      if (widget.checkUpdates) {
        final lang = context.read<AppState>().lang;
        StorePrompts.checkUpdate(messengerKey, readyText: tx(lang, 'update_ready'), restartText: tx(lang, 'restart'));
      }
    });
  }

  void go(int i) {
    messengerKey.currentState?.hideCurrentSnackBar();
    setState(() => tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['', context.t('tab_browse'), context.t('suggest_title'), context.t('fav_title')];
    return Scaffold(
      appBar: tab == 0
          ? null
          : AppBar(
              title: Text(titles[tab]),
              actions: [
                IconButton(
                  tooltip: context.t('settings'),
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                ),
              ],
            ),
      body: SafeArea(
        top: tab != 0,
        bottom: false,
        child: IndexedStack(index: tab, children: [
          const SearchScreen(),
          const BrowseScreen(),
          const SuggestScreen(),
          const FavoritesScreen(),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.search), label: context.t('tab_search')),
          NavigationDestination(icon: const Icon(Icons.sort_by_alpha), label: context.t('tab_browse')),
          NavigationDestination(icon: const Icon(Icons.auto_awesome_outlined), selectedIcon: const Icon(Icons.auto_awesome), label: context.t('tab_suggest')),
          NavigationDestination(icon: const Icon(Icons.favorite_border_rounded), selectedIcon: const Icon(Icons.favorite_rounded), label: context.t('tab_favorites')),
        ],
      ),
    );
  }
}
