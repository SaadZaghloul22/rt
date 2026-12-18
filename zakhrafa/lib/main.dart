import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'l10n/strings.dart';
import 'process_text.dart';
import 'screens/decorate_screen.dart';
import 'screens/games_screen.dart';
import 'screens/saved_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/symbols_screen.dart';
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
  Ads.init(const AdIds('ca-app-pub-1982414703735990/5780698760', 'ca-app-pub-1982414703735990/8151022875'));
  runApp(ZkRoot(app: AppState(prefs, defaultLang: guessLang())));
}

/// Entry point of ProcessTextActivity ("Fancy text" in other apps' text
/// selection menu). Kept separate from [main]: no ads, no update checks.
@pragma('vm:entry-point')
Future<void> processTextMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  var text = '';
  var readOnly = false;
  try {
    final m = await processTextChannel.invokeMapMethod<String, dynamic>('getText');
    text = (m?['text'] as String?) ?? '';
    readOnly = (m?['readOnly'] as bool?) ?? false;
  } on PlatformException {
    // Opened without a selection: start empty, the user can type.
  }
  runApp(ProcessTextApp(
    text: text,
    readOnly: readOnly,
    lang: prefs.getString('lang') ?? guessLang(),
    themeMode: prefs.getInt('theme') ?? 0,
  ));
}

class ZkRoot extends StatelessWidget {
  final AppState app;
  final bool checkUpdates;
  const ZkRoot({super.key, required this.app, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
        value: app,
        child: ZkApp(checkUpdates: checkUpdates),
      );
}

class ZkApp extends StatelessWidget {
  final bool checkUpdates;
  const ZkApp({super.key, this.checkUpdates = true});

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
  final decorateKey = GlobalKey<DecorateScreenState>();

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
    setState(() => tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['', context.t('games_title'), context.t('symbols_title'), context.t('saved_title')];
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
          DecorateScreen(key: decorateKey),
          const GamesScreen(),
          SymbolsScreen(onAdd: (s) {
            final st = decorateKey.currentState;
            if (st == null) return;
            st.setInput('${st.ctl.text}$s');
            go(0);
          }),
          const SavedScreen(),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.auto_awesome_outlined), selectedIcon: const Icon(Icons.auto_awesome), label: context.t('tab_decorate')),
          NavigationDestination(icon: const Icon(Icons.sports_esports_outlined), selectedIcon: const Icon(Icons.sports_esports), label: context.t('tab_games')),
          NavigationDestination(icon: const Icon(Icons.emoji_symbols_rounded), label: context.t('tab_symbols')),
          NavigationDestination(icon: const Icon(Icons.star_border_rounded), selectedIcon: const Icon(Icons.star_rounded), label: context.t('tab_saved')),
        ],
      ),
    );
  }
}
