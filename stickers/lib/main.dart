import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_ids.dart';
import 'ads/ads.dart';
import 'data/packs.dart';
import 'kit/kit.dart';
import 'screens/home_screen.dart';
import 'services/store_prompts.dart';

const appInfo = AppInfo(
  name: 'ملصقات ضحك',
  version: '1.0.0',
  package: 'com.mulsaqat.dahk',
  privacyDoc: 'PRIVACY-STICKERS.md',
  shareLine: 'ملصقات عربي للواتساب، وتقدر تعمل ملصقات باسمك',
  seed: Color(0xFF0B6B3C),
  accent: Color(0xFFFFC93C),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  await StorePrompts.init(prefs);
  final packs = await loadPacks();
  Ads.init(adIds);
  runApp(StickersApp(packs: packs, bridge: StickerBridge()));
}

class StickersApp extends StatelessWidget {
  final List<StickerPack> packs;
  final StickerBridge bridge;
  final bool checkUpdates;
  const StickersApp({super.key, required this.packs, required this.bridge, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => KitApp(info: appInfo, checkUpdates: checkUpdates, home: HomeScreen(packs: packs, bridge: bridge));
}
