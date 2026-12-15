import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'l10n/strings.dart';
import 'screens/alerts_screen.dart';
import 'screens/convert_screen.dart';
import 'screens/rates_screen.dart';
import 'screens/remit_screen.dart';
import 'screens/settings_screen.dart';
import 'services/background.dart';
import 'services/store_prompts.dart';
import 'services/widget_sync.dart';
import 'state/alerts.dart';
import 'state/app_state.dart';
import 'ads/ads.dart';

final navigatorKey = GlobalKey<NavigatorState>();
final messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  await StorePrompts.init(prefs);
  final alerts = AlertController(prefs);
  Ads.init(const AdIds('ca-app-pub-1982414703735990/3585091909', 'ca-app-pub-1982414703735990/4103966656'));
  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AppState(prefs, RatesService(prefs))),
      ChangeNotifierProvider.value(value: alerts),
    ],
    child: const FxApp(),
  ));
  Future(() async {
    await Notifier.instance.init();
    await syncWork(alerts.anyEnabled);
  });
}

class FxApp extends StatelessWidget {
  const FxApp({super.key});

  @override
  Widget build(BuildContext context) {
    final lang = context.select<AppState, String>((s) => s.lang);
    final mode = context.select<AppState, int>((s) => s.themeMode);
    return MaterialApp(
      navigatorObservers: [Ads.observer],
      builder: (context, child) => AdsFrame(child: child!),
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: messengerKey,
      title: texts[lang]!['app']!,
      debugShowCheckedModeBanner: false,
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
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int tab = 0;
  late final AppState _app;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppState>();
    _app.addListener(_onRates);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _app.start();
      if (_app.autoRefresh) {
        StorePrompts.checkUpdate(messengerKey, readyText: tx(_app.lang, 'update_ready'), restartText: tx(_app.lang, 'restart'));
      }
    });
  }

  String? _seen;

  /// On fresh rates (or a new pair/language): check alerts and update the home-screen widget.
  Future<void> _onRates() async {
    final r = _app.rates;
    if (r == null || !_app.autoRefresh) return;
    final key = '${r.fetchedAt}|${_app.from}|${_app.to}|${_app.lang}|${_app.history.length}';
    if (key == _seen) return;
    final fresh = _seen == null || !_seen!.startsWith('${r.fetchedAt}|');
    _seen = key;
    WidgetSync.push(WidgetSync.data(from: _app.from, to: _app.to, rates: r, lang: _app.lang, history: _app.history));
    if (!fresh || !mounted) return;
    final alerts = context.read<AlertController>();
    final fired = await alerts.check(r.values);
    for (final a in fired) {
      await Notifier.instance.showFired(a, _app.lang);
    }
    if (fired.isNotEmpty) await syncWork(alerts.anyEnabled);
  }

  @override
  void dispose() {
    _app.removeListener(_onRates);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _app.start();
      final alerts = context.read<AlertController>();
      alerts.reload().then((_) => syncWork(alerts.anyEnabled));
    }
  }

  void go(int i) => setState(() => tab = i);

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(
            index: tab, children: const [ConvertScreen(), RemitScreen(), RatesScreen(), AlertsScreen(), SettingsScreen()]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: go,
          destinations: [
            NavigationDestination(icon: const Icon(Icons.currency_exchange), label: context.t('convert')),
            NavigationDestination(icon: const Icon(Icons.send_outlined), selectedIcon: const Icon(Icons.send), label: context.t('remit')),
            NavigationDestination(icon: const Icon(Icons.list_alt), label: context.t('rates')),
            NavigationDestination(
                icon: const Icon(Icons.notifications_outlined),
                selectedIcon: const Icon(Icons.notifications),
                label: context.t('alerts')),
            NavigationDestination(icon: const Icon(Icons.settings_outlined), selectedIcon: const Icon(Icons.settings), label: context.t('settings')),
          ],
        ),
      );
}
