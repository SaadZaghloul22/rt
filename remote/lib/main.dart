import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_ids.dart';
import 'ads/ads.dart';
import 'ir/codes.dart';
import 'ir/ir.dart';
import 'kit/kit.dart';
import 'screens/home_screen.dart';
import 'services/store_prompts.dart';
import 'store/remotes.dart';

const appInfo = AppInfo(
  name: 'ريموت البيت',
  version: '1.0.0',
  package: 'com.remote.ashaa',
  privacyDoc: 'PRIVACY-REMOTE.md',
  shareLine: 'الموبايل بقى ريموت للمكيف والتلفزيون، بأشعة IR ومن غير نت',
  seed: Color(0xFF3A3F94),
  accent: Color(0xFFFFB454),
  brightness: Brightness.dark,
  surface: Color(0xFF191B45),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  await StorePrompts.init(prefs);
  final codes = await Codes.load(rootBundle);
  await Ir.check();
  Ads.init(adIds);
  runApp(RemoteApp(remotes: Remotes(prefs, codes)));
}

class RemoteApp extends StatelessWidget {
  final Remotes remotes;
  final bool checkUpdates;
  const RemoteApp({super.key, required this.remotes, this.checkUpdates = true});

  @override
  Widget build(BuildContext context) => KitApp(info: appInfo, checkUpdates: checkUpdates, home: HomeScreen(remotes: remotes));
}
