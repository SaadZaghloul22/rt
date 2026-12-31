import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_ids.dart';
import 'ads/ads.dart';
import 'core/say.dart';
import 'kit/kit.dart';
import 'kit/sound.dart';
import 'screens/shell.dart';
import 'services/store_prompts.dart';

const appInfo = AppInfo(
  name: 'محاكي الطبلون',
  version: '1.1.0',
  package: 'com.tablon.simulator',
  privacyDoc: 'PRIVACY-TABLON.md',
  shareLine: 'دوّر العربية من موبايلك، واعرف معنى كل لمبة في الطبلون',
  seed: Color(0xFF2B3442),
  accent: Color(0xFFFFB020),
  brightness: Brightness.dark,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  StorePrompts.cardAfter = 4;
  await StorePrompts.init(prefs);
  Dialect.init(prefs, country: PlatformDispatcher.instance.locale.countryCode);
  Sfx.muted.value = prefs.getBool('muted') ?? false;
  Sfx.init();
  Ads.init(adIds);
  runApp(TablonApp(prefs: prefs));
}

class TablonApp extends StatelessWidget {
  final SharedPreferences prefs;
  final bool checkUpdates;
  const TablonApp({super.key, required this.prefs, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => KitApp(info: appInfo, checkUpdates: checkUpdates, home: ValueListenableBuilder<bool>(
        valueListenable: Dialect.egyptian,
        builder: (_, eg, _) => Shell(key: ValueKey(eg), prefs: prefs),
      ));
}
