import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_ids.dart';
import 'ads/ads.dart';
import 'game/kiosk.dart';
import 'kit/kit.dart';
import 'kit/sound.dart';
import 'screens/evening_screen.dart';
import 'services/store_prompts.dart';

const appInfo = AppInfo(
  name: 'صاحب الكشك',
  version: '1.0.0',
  package: 'com.sahib.kiosk',
  privacyDoc: 'PRIVACY-KIOSK.md',
  shareLine: 'فتحت كشك في الحارة، وأم حسن بتفاصلني في كل حاجة',
  seed: Color(0xFFB03A24),
  accent: Color(0xFFF2B134),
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
  runApp(KioskApp(kiosk: Kiosk(prefs)));
}

class KioskApp extends StatelessWidget {
  final Kiosk kiosk;
  final bool checkUpdates;
  const KioskApp({super.key, required this.kiosk, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => KitApp(info: appInfo, checkUpdates: checkUpdates, home: EveningScreen(kiosk: kiosk));
}
