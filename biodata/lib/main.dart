import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_ids.dart';
import 'ads/ads.dart';
import 'data/bio.dart';
import 'data/words.dart';
import 'kit/kit.dart';
import 'screens/home_screen.dart';
import 'services/store_prompts.dart';

final appInfo = AppInfo(
  name: words['en']!['app']!,
  names: {for (final l in spoken) l: words[l]!['app']!},
  version: '1.0.0',
  package: 'com.rishta.nikahbiodata',
  privacyDoc: 'PRIVACY-BIODATA.md',
  shareLine: words['en']!['line']!,
  shareLines: {for (final l in spoken) l: words[l]!['line']!},
  seed: Pal.green,
  accent: Pal.gold,
  surface: Pal.ground,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  Lang.init(prefs);
  await StorePrompts.init(prefs);
  Ads.init(adIds);
  runApp(BiodataApp(desk: Desk(prefs)));
}

class BiodataApp extends StatelessWidget {
  final Desk desk;
  final bool checkUpdates;
  const BiodataApp({super.key, required this.desk, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => KitApp(info: appInfo, languages: spoken, checkUpdates: checkUpdates, home: HomeScreen(desk: desk));
}
