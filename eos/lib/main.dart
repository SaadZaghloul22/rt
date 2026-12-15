import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'services/store_prompts.dart';
import 'core/theme.dart';
import 'l10n/strings.dart';
import 'screens/about_screen.dart';
import 'screens/calculator_screen.dart';
import 'screens/history_screen.dart';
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
  Ads.init(const AdIds('ca-app-pub-1982414703735990/6064924747', 'ca-app-pub-1982414703735990/4295538348'));
  runApp(ChangeNotifierProvider(create: (_) => AppState(prefs), child: const EosApp()));
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final ar = (prefs.getString('lang') ?? 'ar') == 'ar';
    StorePrompts.checkUpdate(messengerKey,
        readyText: ar ? 'تم تنزيل تحديث جديد' : 'A new update has been downloaded', restartText: ar ? 'إعادة التشغيل' : 'Restart');
  });
}

class EosApp extends StatelessWidget {
  const EosApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return MaterialApp(
      navigatorObservers: [Ads.observer],
      builder: (context, child) => AdsFrame(child: child!),
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: messengerKey,
      title: texts[s.lang]!['app']!,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][s.themeMode.clamp(0, 2)],
      locale: Locale(s.lang),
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

class HomeShellState extends State<HomeShell> {
  int tab = 0;
  void go(int i) => setState(() => tab = i);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: tab, children: const [CalculatorScreen(), HistoryScreen(), AboutScreen()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.calculate_outlined), selectedIcon: const Icon(Icons.calculate), label: context.t('calc')),
          NavigationDestination(
              icon: const Icon(Icons.history), selectedIcon: const Icon(Icons.history_toggle_off), label: context.t('history')),
          NavigationDestination(
              icon: const Icon(Icons.info_outline), selectedIcon: const Icon(Icons.info), label: context.t('about')),
        ],
      ),
    );
  }
}
