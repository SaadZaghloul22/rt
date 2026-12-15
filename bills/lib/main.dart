import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'data/tariff_store.dart';
import 'l10n/strings.dart';
import 'screens/calculator_screen.dart';
import 'screens/devices_screen.dart';
import 'screens/history_screen.dart';
import 'screens/prices_screen.dart';
import 'screens/settings_screen.dart';
import 'services/store_prompts.dart';
import 'state/app_state.dart';
import 'state/bill_input.dart';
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
  Ads.init(const AdIds('ca-app-pub-1982414703735990/8837418588', 'ca-app-pub-1982414703735990/4547508145'));
  runApp(BillsRoot(
    app: AppState(prefs, defaultLang: guessLang(), defaultRegion: regionForCountry(ui.PlatformDispatcher.instance.locale.countryCode)),
    tariffs: TariffStore(prefs),
  ));
}

/// Providers; tests pass a ready tariff book.
class BillsRoot extends StatelessWidget {
  final AppState app;
  final TariffStore tariffs;
  final bool checkUpdates;
  const BillsRoot({super.key, required this.app, required this.tariffs, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: app),
          ChangeNotifierProvider.value(value: tariffs),
        ],
        child: BillsApp(checkUpdates: checkUpdates),
      );
}

class BillsApp extends StatelessWidget {
  final bool checkUpdates;
  const BillsApp({super.key, this.checkUpdates = true});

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
      context.read<TariffStore>().load(DefaultAssetBundle.of(context));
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
    final titles = [context.t('app'), context.t('devices_title'), context.t('history_title'), context.t('prices_title')];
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
        child: IndexedStack(index: tab, children: [
          const CalculatorScreen(),
          DevicesScreen(onUseInCalc: () => go(0)),
          const HistoryScreen(),
          const PricesScreen(),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.calculate_outlined), selectedIcon: const Icon(Icons.calculate), label: context.t('tab_calc')),
          NavigationDestination(icon: const Icon(Icons.kitchen_outlined), selectedIcon: const Icon(Icons.kitchen), label: context.t('tab_devices')),
          NavigationDestination(icon: const Icon(Icons.receipt_long_outlined), selectedIcon: const Icon(Icons.receipt_long), label: context.t('tab_history')),
          NavigationDestination(icon: const Icon(Icons.price_change_outlined), selectedIcon: const Icon(Icons.price_change), label: context.t('tab_prices')),
        ],
      ),
    );
  }
}
