import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'data/countries.dart';
import 'data/ledger_db.dart';
import 'l10n/strings.dart';
import 'screens/home_screen.dart';
import 'screens/lock_screen.dart';
import 'services/alerts.dart';
import 'services/store_prompts.dart';
import 'state/app_state.dart';
import 'state/ledger.dart';
import 'widgets/common.dart';
import 'ads/ads.dart';

/// Arabic phones get Arabic, Urdu phones Urdu, everyone else English.
String guessLang() {
  final l = ui.PlatformDispatcher.instance.locale.languageCode;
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
  final ledger = Ledger(await LedgerDb.open());
  await ledger.refresh();
  Ads.init(const AdIds('ca-app-pub-1982414703735990/5669018129', 'ca-app-pub-1982414703735990/3957636158'));
  AlertsKeeper(app, ledger);
  runApp(DaftarRoot(app: app, ledger: ledger));
}

class DaftarRoot extends StatelessWidget {
  final AppState app;
  final Ledger ledger;
  final bool checkUpdates;
  const DaftarRoot({super.key, required this.app, required this.ledger, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: app),
          ChangeNotifierProvider.value(value: ledger),
        ],
        child: DaftarApp(checkUpdates: checkUpdates),
      );
}

class DaftarApp extends StatefulWidget {
  final bool checkUpdates;
  const DaftarApp({super.key, this.checkUpdates = true});

  @override
  State<DaftarApp> createState() => DaftarAppState();
}

class DaftarAppState extends State<DaftarApp> with WidgetsBindingObserver {
  bool locked = false;
  DateTime? _paused;

  @override
  void initState() {
    super.initState();
    locked = context.read<AppState>().pinOn;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.checkUpdates) return;
      final lang = context.read<AppState>().lang;
      StorePrompts.checkUpdate(messengerKey, readyText: tx(lang, 'update_ready'), restartText: tx(lang, 'restart'));
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _paused = DateTime.now();
    if (state == AppLifecycleState.resumed) {
      final away = _paused == null ? Duration.zero : DateTime.now().difference(_paused!);
      _paused = null;
      // A short trip to WhatsApp or the share sheet does not lock the book again.
      if (context.read<AppState>().pinOn && away > const Duration(minutes: 2)) setState(() => locked = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.select<AppState, String>((s) => s.lang);
    final mode = context.select<AppState, int>((s) => s.themeMode);
    return MaterialApp(
      navigatorObservers: [Ads.observer],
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
      home: const HomeScreen(),
      builder: (context, child) => Stack(children: [
        if (child != null) AdsFrame(child: child),
        if (locked) Positioned.fill(child: LockScreen(onUnlocked: () => setState(() => locked = false))),
      ]),
    );
  }
}
