import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_ids.dart';
import 'ads/ads.dart';
import 'data/state.dart';
import 'kit/kit.dart';
import 'screens/home_screen.dart';
import 'services/face_reader.dart';
import 'services/store_prompts.dart';

const appInfo = AppInfo(
  name: 'قصة لوشك',
  version: '1.0.0',
  package: 'com.qassa.washak',
  privacyDoc: 'PRIVACY-HAIRCUT.md',
  shareLine: 'اعرف شكل وشك، والقصة والنضارة والدقن أو الطرحة اللي تليق عليك',
  seed: Color(0xFF1F3A5F),
  accent: Color(0xFFD64545),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  await StorePrompts.init(prefs);
  Ads.init(adIds);
  runApp(HaircutApp(look: LookState(prefs), reader: MlFaceReader()));
}

class HaircutApp extends StatelessWidget {
  final LookState look;
  final FaceReader reader;
  final bool checkUpdates;
  const HaircutApp({super.key, required this.look, required this.reader, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => KitApp(info: appInfo, checkUpdates: checkUpdates, home: HomeScreen(look: look, reader: reader));
}
