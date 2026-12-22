import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_ids.dart';
import 'ads/ads.dart';
import 'data/beads.dart';
import 'data/pattern.dart';
import 'data/words.dart';
import 'kit/kit.dart';
import 'screens/home_screen.dart';
import 'services/store_prompts.dart';

final appInfo = AppInfo(
  name: words['en']!['app']!,
  names: {for (final l in spoken) l: words[l]!['app']!},
  version: '1.0.0',
  package: 'com.photobeads.pattern',
  privacyDoc: 'PRIVACY-BEADS.md',
  shareLine: words['en']!['line']!,
  shareLines: {for (final l in spoken) l: words[l]!['line']!},
  seed: Pal.blue,
  accent: Pal.coral,
  surface: Pal.ground,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  Lang.init(prefs);
  await StorePrompts.init(prefs);
  final box = Box(prefs, await loadBrands(), await loadReady());
  Ads.init(adIds);
  runApp(BeadsApp(box: box));
}

class BeadsApp extends StatelessWidget {
  final Box box;
  final bool checkUpdates;
  const BeadsApp({super.key, required this.box, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => KitApp(info: appInfo, languages: spoken, checkUpdates: checkUpdates, home: HomeScreen(box: box));
}
