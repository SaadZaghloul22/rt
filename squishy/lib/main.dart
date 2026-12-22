import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_ids.dart';
import 'ads/ads.dart';
import 'game/shelf.dart';
import 'kit/kit.dart';
import 'kit/sound.dart';
import 'screens/play_screen.dart';
import 'services/store_prompts.dart';

const appInfo = AppInfo(
  name: 'سكوشي أكلات',
  version: '1.0.0',
  package: 'com.squishy.akalat',
  privacyDoc: 'PRIVACY-SQUISHY.md',
  shareLine: 'اعصر سمبوسة وقطايف وكنافة طرية وجمّع الرف كله',
  seed: Color(0xFFC4472A),
  accent: Color(0xFFFFB23E),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  await StorePrompts.init(prefs);
  Sfx.muted.value = prefs.getBool('muted') ?? false;
  Sfx.init();
  Ads.init(adIds);
  runApp(SquishyApp(shelf: Shelf(prefs)));
}

class SquishyApp extends StatelessWidget {
  final Shelf shelf;
  final bool checkUpdates;
  const SquishyApp({super.key, required this.shelf, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => KitApp(info: appInfo, checkUpdates: checkUpdates, home: PlayScreen(shelf: shelf));
}
