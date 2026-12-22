import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_ids.dart';
import 'ads/ads.dart';
import 'data/look.dart';
import 'data/words.dart';
import 'kit/kit.dart';
import 'screens/home_screen.dart';
import 'services/store_prompts.dart';

final appInfo = AppInfo(
  name: words['en']!['app']!,
  names: {for (final l in spoken) l: words[l]!['app']!},
  version: '1.0.0',
  package: 'com.naqsha.henna',
  privacyDoc: 'PRIVACY-HENNA.md',
  shareLine: words['en']!['line']!,
  shareLines: {for (final l in spoken) l: words[l]!['line']!},
  seed: Pal.wine,
  accent: Pal.gold,
  surface: Pal.cream,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  Lang.init(prefs);
  await StorePrompts.init(prefs);
  Ads.init(adIds);
  runApp(HennaApp(shelf: Shelf(prefs)));
}

class HennaApp extends StatelessWidget {
  final Shelf shelf;
  final bool checkUpdates;

  /// Where today's wall of designs starts; fixed in tests.
  final int? wall;
  const HennaApp({super.key, required this.shelf, this.checkUpdates = true, this.wall});

  @override
  Widget build(BuildContext context) => KitApp(
        info: appInfo,
        languages: spoken,
        checkUpdates: checkUpdates,
        home: HomeScreen(shelf: shelf, wall: wall ?? DateTime.now().difference(DateTime(2026)).inDays * 1000),
      );
}
