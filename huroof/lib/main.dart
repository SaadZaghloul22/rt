import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game/data.dart';
import 'game/progress.dart';
import 'screens/home_screen.dart';
import 'services/store_prompts.dart';
import 'widgets/backdrop.dart';
import 'ads/ads.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  await StorePrompts.init(prefs);
  final data = await GameData.load();
  Ads.init(const AdIds('ca-app-pub-1982414703735990/6402826939', 'ca-app-pub-1982414703735990/3533809378'));
  runApp(HuroofApp(progress: Progress(prefs, data)));
}

class HuroofApp extends StatefulWidget {
  final Progress progress;
  final bool checkUpdates;
  const HuroofApp({super.key, required this.progress, this.checkUpdates = true});

  @override
  State<HuroofApp> createState() => _HuroofAppState();
}

class _HuroofAppState extends State<HuroofApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.checkUpdates) {
        StorePrompts.checkUpdate(messengerKey, readyText: 'تم تنزيل تحديث جديد', restartText: 'إعادة التشغيل');
      }
    });
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
        value: widget.progress,
        child: MaterialApp(
      navigatorObservers: [Ads.observer],
      builder: (context, child) => AdsFrame(child: child!),
          title: 'توصيل حروف',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: messengerKey,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: ThemeData(
            useMaterial3: true,
            fontFamily: 'Cairo',
            colorScheme: ColorScheme.fromSeed(seedColor: Palette.ink, primary: Palette.ink, secondary: Palette.gold),
            appBarTheme: const AppBarTheme(centerTitle: false, titleTextStyle: TextStyle(fontFamily: 'Cairo', fontSize: 20, fontWeight: FontWeight.w800, color: Palette.ink)),
          ),
          home: const HomeScreen(),
        ),
      );
}
