import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'l10n/strings.dart';
import 'screens/coach_screen.dart';
import 'screens/cv_screen.dart';
import 'screens/jobs_screen.dart';
import 'screens/more_screen.dart';
import 'screens/search_screen.dart';
import 'services/ai_service.dart';
import 'services/career_ai.dart';
import 'services/jobs_service.dart';
import 'services/store_prompts.dart';
import 'services/world_jobs.dart';
import 'state/app_state.dart';
import 'ads/ads.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  await StorePrompts.init(prefs);
  Ads.init(const AdIds('ca-app-pub-1982414703735990/6019683557', 'ca-app-pub-1982414703735990/3055618022'));
  runApp(JobsRoot(
    app: AppState(prefs),
    ai: CareerAi(PollinationsBackend()),
    jobs: JobsService(),
    world: WorldJobsService(cacheDir: getApplicationSupportDirectory),
  ));
}

/// Providers for the app; tests pass fakes for the AI and the jobs feeds.
class JobsRoot extends StatelessWidget {
  final AppState app;
  final CareerAi ai;
  final JobsService jobs;
  final WorldJobsService world;
  const JobsRoot({super.key, required this.app, required this.ai, required this.jobs, required this.world});

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: app),
          Provider.value(value: ai),
          Provider.value(value: jobs),
          Provider.value(value: world),
        ],
        child: const JobsApp(),
      );
}

class JobsApp extends StatelessWidget {
  const JobsApp({super.key});

  @override
  Widget build(BuildContext context) {
    final lang = context.select<AppState, String>((s) => s.lang);
    final mode = context.select<AppState, int>((s) => s.themeMode);
    return MaterialApp(
      navigatorObservers: [Ads.observer],
      builder: (context, child) => AdsFrame(child: child!),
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

final messengerKey = GlobalKey<ScaffoldMessengerState>();

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  static HomeShellState? of(BuildContext context) => context.findAncestorStateOfType<HomeShellState>();

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> {
  int tab = 0;
  final jobsKey = GlobalKey<JobsScreenState>();

  /// Off in widget tests and screenshots (no Play services there).
  static bool checkUpdates = true;

  @override
  void initState() {
    super.initState();
    if (checkUpdates) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final lang = context.read<AppState>().lang;
        StorePrompts.checkUpdate(messengerKey, readyText: texts[lang]!['update_ready']!, restartText: texts[lang]!['restart']!);
      });
    }
  }

  void go(int i) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() => tab = i);
    if (i == 1) WidgetsBinding.instance.addPostFrameCallback((_) => jobsKey.currentState?.ensureLoaded());
  }

  /// Opens the jobs tab already searching for [query] in [country].
  void openJobs(String query, {String? country}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() => tab = 1);
    WidgetsBinding.instance.addPostFrameCallback((_) => jobsKey.currentState?.searchFor(query, country: country));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: tab, children: [
          const SearchScreen(),
          JobsScreen(key: jobsKey),
          const CvScreen(),
          const CoachScreen(),
          const MoreScreen(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: go,
          destinations: [
            NavigationDestination(icon: const Icon(Icons.travel_explore), label: context.t('tab_search')),
            NavigationDestination(
                icon: const Icon(Icons.work_outline), selectedIcon: const Icon(Icons.work), label: context.t('tab_jobs')),
            NavigationDestination(
                icon: const Icon(Icons.description_outlined), selectedIcon: const Icon(Icons.description), label: context.t('tab_cv')),
            NavigationDestination(icon: const Icon(Icons.auto_awesome_outlined), selectedIcon: const Icon(Icons.auto_awesome), label: context.t('tab_coach')),
            NavigationDestination(icon: const Icon(Icons.more_horiz), label: context.t('tab_more')),
          ],
        ),
      );
}
