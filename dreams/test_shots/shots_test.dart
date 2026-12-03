// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dreams/data/dictionary.dart';
import 'package:dreams/main.dart';
import 'package:dreams/screens/entry_screen.dart';
import 'package:dreams/services/ai_service.dart';
import 'package:dreams/services/interpreter.dart';
import 'package:dreams/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders store screens. The AI readings are fetched LIVE first (CI has
/// internet) — a check that the key-less service works — then replayed.
Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
  }
  await cairo.load();
  await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

class Recorder implements AiBackend {
  final AiBackend live;
  final List<String> answers = [];
  final List<String> log = [];
  Recorder(this.live);

  @override
  Future<String> complete(List<Map<String, String>> messages, {bool json = false}) async {
    final sw = Stopwatch()..start();
    try {
      final a = await live.complete(messages, json: json);
      log.add('LIVE OK ${sw.elapsedMilliseconds}ms ${a.length} chars');
      answers.add(a);
      return a;
    } catch (e) {
      log.add('LIVE FAIL ${sw.elapsedMilliseconds}ms $e');
      rethrow;
    }
  }
}

class Replay implements AiBackend {
  final List<String> answers;
  var _i = 0;
  Replay(this.answers);
  @override
  Future<String> complete(List<Map<String, String>> messages, {bool json = false}) async =>
      answers.isEmpty ? '' : answers[(_i++) % answers.length];
}

const dreams = {
  'ar': 'رأيت أني أمشي على شاطئ البحر وقت الفجر، ثم وجدت خاتماً من ذهب في الرمل فلبسته، وكان المطر ينزل خفيفاً وأنا فرحانة.',
  'en': 'I was walking on a beach at dawn and found a gold ring in the sand. I put it on while light rain was falling, and I felt happy.',
};

const canned = {
  'ar': '{"summary":"رؤيا مبشّرة في مجملها، قد تدل على خير قريب وزواج أو استقرار، والله أعلم.",'
      '"symbols":[{"symbol":"البحر","meaning":"قد يدل عند النابلسي على السلطان أو العلم الواسع، والمشي على شاطئه أمن من الخوف."},'
      '{"symbol":"خاتم الذهب","meaning":"قد يدل للمرأة على الزواج أو الزينة والفرح."},'
      '{"symbol":"المطر الخفيف","meaning":"رحمة ورزق إن كان بلا ضرر، كما قال المعبّرون."}],'
      '"traditional":"اجتماع البحر وقت الفجر مع خاتم الذهب والمطر الخفيف يدل في كتب التعبير على فرج ورزق يأتيان بهدوء، وفرح الرائية في المنام علامة خير.",'
      '"reflection":"قد يعكس الحلم شعوراً بالطمأنينة وانتظاراً لبداية جديدة في حياتك.",'
      '"advice":"احمدي الله عليها وحدّثي بها من تحبين.","disturbing":false}',
  'en': '{"summary":"A largely hopeful dream that may point to coming good, such as marriage or stability — and Allah knows best.",'
      '"symbols":[{"symbol":"The sea","meaning":"For al-Nabulsi it may indicate authority or vast knowledge; walking on its shore suggests safety."},'
      '{"symbol":"A gold ring","meaning":"For a woman it may indicate marriage, adornment and joy."},'
      '{"symbol":"Light rain","meaning":"Mercy and provision when it causes no harm, as the interpreters said."}],'
      '"traditional":"The sea at dawn, a gold ring and gentle rain together suggest relief and provision arriving calmly; your joy in the dream is a good sign.",'
      '"reflection":"It may mirror a sense of calm and the hope for a new beginning.",'
      '"advice":"Praise Allah for it and share it with people you love.","disturbing":false}',
};

void main() {
  const size = Size(412, 915);
  const ratio = 2.625;
  final shotKey = GlobalKey();

  Future<void> settle(WidgetTester t, [int ms = 800]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t, 500);
    await t.runAsync(() async {
      final ro = shotKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: ratio);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('screenshots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('screenshots', (tester) async {
    HttpOverrides.global = null;
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await loadFonts();
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    final dict = DreamDictionary.parse(File('assets/data/dreams.json.gz').readAsBytesSync());

    for (final lang in ['ar', 'en']) {
      // Live reading for this dream (logged), canned when the service is down.
      final rec = Recorder(PollinationsBackend(minGap: const Duration(seconds: 4)));
      var live = '';
      await tester.runAsync(() async {
        try {
          final r = await Interpreter(rec).interpret(
              dream: dreams[lang]!, symbols: dict.symbolsIn(dreams[lang]!), gender: 'f', status: 'single', lang: lang);
          live = rec.answers.last;
          debugPrint('[$lang] LIVE READING: ${r.summary} | symbols ${r.symbols.length} | disturbing ${r.disturbing}');
        } catch (e) {
          debugPrint('[$lang] LIVE READING FAILED $e');
        }
        if (lang == 'en') {
          try {
            final t = await Interpreter(rec).explainEntry(dict.search('خاتم').first.entry);
            debugPrint('[en] LIVE EXPLAIN: ${t.length > 300 ? t.substring(0, 300) : t}');
          } catch (e) {
            debugPrint('[en] LIVE EXPLAIN FAILED $e');
          }
        }
      });
      for (final l in rec.log) {
        debugPrint('[$lang] $l');
      }
      debugPrint('[$lang] RAW: ${live.length > 800 ? live.substring(0, 800) : live}');
      // Store screens use the canned reading so the copy is reviewed; the live one is logged above.
      final replay = Replay([canned[lang]!]);

      SharedPreferences.setMockInitialValues({
        'lang': lang,
        'theme': 1,
        'recent': lang == 'ar' ? ['الخاتم', 'المطر'] : ['خاتم'],
      });
      final app = AppState(await SharedPreferences.getInstance());
      app.setProfile(const Profile(gender: 'f', status: 'single'));
      await tester.pumpWidget(RepaintBoundary(
        key: shotKey,
        child: DreamsRoot(app: app, dict: DictionaryStore.ready(dict), interpreter: Interpreter(replay), checkUpdates: false),
      ));
      await settle(tester);
      final p = lang == 'ar' ? '' : 'en_';
      await shot(tester, '${p}01_home');

      await tester.enterText(find.byKey(const Key('search-field')), lang == 'ar' ? 'ثعبان' : 'خاتم');
      await settle(tester, 600);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await shot(tester, '${p}02_results');

      final entry = dict.search(lang == 'ar' ? 'ثعبان' : 'خاتم').first.entry;
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(MaterialPageRoute(builder: (_) => EntryScreen(entry: entry)));
      await settle(tester);
      await shot(tester, '${p}03_entry');
      nav.pop();
      await settle(tester);

      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      shell.go(1);
      await settle(tester);
      await tester.enterText(find.byKey(const Key('dream-field')), dreams[lang]!);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await shot(tester, '${p}04_write');

      await tester.ensureVisible(find.byKey(const Key('interpret-btn')));
      await tester.tap(find.byKey(const Key('interpret-btn')));
      await settle(tester, 1500);
      messengerKey.currentState?.removeCurrentSnackBar();
      await tester.ensureVisible(find.byKey(const Key('reading-card')));
      await settle(tester);
      await shot(tester, '${p}05_reading');

      if (lang == 'ar') {
        shell.go(2);
        await settle(tester);
        await shot(tester, '06_index');
        shell.go(3);
        await settle(tester);
        await shot(tester, '07_journal');
        app.setTheme(2);
        shell.go(0);
        await settle(tester);
        await tester.enterText(find.byKey(const Key('search-field')), '');
        await settle(tester, 600);
        await shot(tester, '08_home_dark');
      }
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }
  });
}
