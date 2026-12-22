import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_ids.dart';
import 'ads/ads.dart';
import 'data/dialects.dart';
import 'kit/kit.dart';
import 'screens/home_screen.dart';
import 'services/store_prompts.dart';

const appInfo = AppInfo(
  name: 'إنت أصلي؟',
  version: '1.0.0',
  package: 'com.lahja.asli',
  privacyDoc: 'PRIVACY-LAHJA.md',
  shareLine: 'اختبر لهجتك: مصري ولا صعيدي ولا كويتي أصلي؟',
  seed: Color(0xFF0E7C66),
  accent: Color(0xFFF5B73B),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  await StorePrompts.init(prefs);
  final dialects = await loadDialects();
  Ads.init(adIds);
  runApp(LahjaApp(dialects: dialects, prefs: prefs));
}

class LahjaApp extends StatelessWidget {
  final List<Dialect> dialects;
  final SharedPreferences prefs;
  final bool checkUpdates;
  const LahjaApp({super.key, required this.dialects, required this.prefs, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => KitApp(
        info: appInfo,
        checkUpdates: checkUpdates,
        home: HomeScreen(dialects: dialects, prefs: prefs),
      );
}
