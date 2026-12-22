import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_ids.dart';
import 'ads/ads.dart';
import 'data/phrases.dart';
import 'data/words.dart';
import 'kit/kit.dart';
import 'screens/common.dart';
import 'screens/home_screen.dart';
import 'screens/setup_screen.dart';
import 'services/store_prompts.dart';
import 'services/voice.dart';

final appInfo = AppInfo(
  name: words['ar']!['app']!,
  names: {for (final l in spoken) l: words[l]!['app']!},
  version: '1.0.0',
  package: 'com.kalam.shoghl',
  privacyDoc: 'PRIVACY-WORKTALK.md',
  shareLine: words['ar']!['line']!,
  shareLines: {for (final l in spoken) l: words[l]!['line']!},
  seed: Pal.orange,
  accent: Pal.sun,
  surface: Pal.ground,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  Lang.init(prefs);
  await StorePrompts.init(prefs);
  final phone = Lang.resolve(spoken, WidgetsBinding.instance.platformDispatcher.locales);
  final talk = Talk(prefs, await loadTopics(), fallback: phone);
  Ads.init(adIds);
  runApp(WorkTalkApp(talk: talk, voice: PhoneVoice()));
}

class WorkTalkApp extends StatefulWidget {
  final Talk talk;
  final Voice voice;
  final bool checkUpdates;
  const WorkTalkApp({super.key, required this.talk, required this.voice, this.checkUpdates = true});

  @override
  State<WorkTalkApp> createState() => _WorkTalkAppState();
}

class _WorkTalkAppState extends State<WorkTalkApp> {
  Talk get talk => widget.talk;

  @override
  void initState() {
    super.initState();
    Lang.picked.addListener(_langChanged);
    talk.addListener(_talkChanged);
  }

  @override
  void dispose() {
    Lang.picked.removeListener(_langChanged);
    talk.removeListener(_talkChanged);
    super.dispose();
  }

  /// The app is written in the language I speak, so both choices are one.
  void _langChanged() {
    final l = Lang.picked.value;
    if (l != null && l != talk.mine) talk.choose(mine: l);
  }

  void _talkChanged() {
    if (Lang.picked.value != talk.mine) Lang.pick(talk.mine);
  }

  @override
  Widget build(BuildContext context) => KitApp(
        info: appInfo,
        languages: spoken,
        checkUpdates: widget.checkUpdates,
        home: ListenableBuilder(
          listenable: talk,
          builder: (_, _) => talk.ready ? HomeScreen(talk: talk, voice: widget.voice) : SetupScreen(talk: talk),
        ),
      );
}
