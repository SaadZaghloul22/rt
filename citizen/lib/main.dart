import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_ids.dart';
import 'ads/ads.dart';
import 'data/bank.dart';
import 'data/study.dart';
import 'kit/kit.dart';
import 'screens/common.dart';
import 'screens/home_screen.dart';
import 'services/store_prompts.dart';
import 'services/voice.dart';

const appInfo = AppInfo(
  name: 'امتحان الجنسية',
  version: '1.0.0',
  package: 'com.jinsiya.bilarabi',
  privacyDoc: 'PRIVACY-CITIZEN.md',
  shareLine: 'أسئلة امتحان الجنسية في ألمانيا وأمريكا بالعربي مع الشرح:',
  seed: Pal.navy,
  accent: Pal.gold,
  surface: Pal.paper,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  await StorePrompts.init(prefs);
  final study = Study(prefs, await loadBank());
  Ads.init(adIds);
  runApp(CitizenApp(study: study, voice: PhoneVoice()));
}

class CitizenApp extends StatelessWidget {
  final Study study;
  final Voice voice;
  final bool checkUpdates;
  const CitizenApp({super.key, required this.study, required this.voice, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => KitApp(info: appInfo, checkUpdates: checkUpdates, home: HomeScreen(study: study, voice: voice));
}
