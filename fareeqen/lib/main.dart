import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_ids.dart';
import 'ads/ads.dart';
import 'game/game.dart';
import 'kit/kit.dart';
import 'screens/setup_screen.dart';
import 'services/store_prompts.dart';

const appInfo = AppInfo(
  name: 'فريقين',
  version: '1.0.0',
  package: 'com.qaada.fareeqen',
  privacyDoc: 'PRIVACY-FAREEQEN.md',
  shareLine: 'مسابقة فريقين على موبايل واحد: أسئلة وألغاز وتحديات للقعدة',
  seed: Color(0xFF5B2A86),
  accent: Color(0xFFFFC24B),
  brightness: Brightness.dark,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  await StorePrompts.init(prefs);
  final categories = await loadCategories();
  Ads.init(adIds);
  runApp(FareeqenApp(categories: categories, prefs: prefs));
}

class FareeqenApp extends StatelessWidget {
  final List<Category> categories;
  final SharedPreferences prefs;
  final bool checkUpdates;
  const FareeqenApp({super.key, required this.categories, required this.prefs, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => KitApp(
        info: appInfo,
        checkUpdates: checkUpdates,
        home: SetupScreen(categories: categories, prefs: prefs),
      );
}
