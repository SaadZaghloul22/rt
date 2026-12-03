import 'dart:io';

import 'package:dreams/core/arabic.dart';
import 'package:dreams/data/dictionary.dart';
import 'package:dreams/main.dart';
import 'package:dreams/services/ai_service.dart';
import 'package:dreams/services/interpreter.dart';
import 'package:dreams/services/store_prompts.dart';
import 'package:dreams/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeAi implements AiBackend {
  String answer;
  Object? error;
  final List<List<Map<String, String>>> calls = [];
  FakeAi(this.answer);

  @override
  Future<String> complete(List<Map<String, String>> messages, {bool json = false}) async {
    calls.add(messages);
    if (error != null) throw error!;
    return answer;
  }
}

const goodAnswer = '''```json
{"summary": "رؤيا خير تدل على رزق قريب إن شاء الله.",
 "symbols": [{"symbol": "الخاتم", "meaning": "قد يدل على الولاية أو الزواج عند النابلسي."},
             {"symbol": "البحر", "meaning": "قد يدل على سلطان أو علم واسع."}],
 "traditional": "اجتماع البحر والخاتم الذهبي في الرؤيا يدل على خير يناله الرائي.",
 "reflection": "قد يعكس الحلم رغبتك في الاستقرار.",
 "advice": "احمد الله واستبشر.",
 "disturbing": false}
```''';

void main() {
  late DreamDictionary dict;

  setUpAll(() async {
    dict = DreamDictionary.parse(File('assets/data/dreams.json.gz').readAsBytesSync());
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  group('arabic', () {
    test('normalisation keeps length for undiacritised text', () {
      expect(Ar.norm('أإآةى'), 'اااهي');
      expect(Ar.norm('الثعبانُ'), 'الثعبان');
      const s = 'رأى في منامه أنّ الحية';
      expect(Ar.norm(s.replaceAll('ّ', '')).length, s.replaceAll('ّ', '').length);
    });
    test('headword keys strip the article and particles', () {
      expect(Ar.key('والثعبان'), 'ثعبان');
      expect(Ar.key('بالماء'), 'ماء');
      expect(Ar.key('دم'), 'دم');
    });
    test('variants reach the classical headword', () {
      expect(Ar.variants(Ar.norm('اسناني')), contains('سن'));
      expect(Ar.variants(Ar.norm('ثعبانا')), contains('ثعبان'));
      expect(Ar.variants(Ar.norm('قطة')), contains('سنور'));
    });
  });

  group('dictionary', () {
    test('both books load with letters and chapters', () {
      expect(dict.entries.length, greaterThan(2400));
      expect(dict.sectionsOf(Source.nabulsi).length, 28);
      expect(dict.sectionsOf(Source.ibnSirin).length, greaterThan(40));
      expect(dict.entries.where((e) => e.source == Source.ibnSirin).length, greaterThan(200));
    });

    test('no entry carries the filtered words or source markers', () {
      final bad = RegExp(r'ms\d|PageV|(?<![\u0621-\u064A])(?:ينكح|الزنا|اليهود|النصارى)(?![\u0621-\u064A])');
      for (final e in dict.entries) {
        expect(bad.hasMatch(e.text) || bad.hasMatch(e.term), isFalse, reason: e.term);
      }
    });

    test('search ranks the headword first', () {
      final hits = dict.search('ثعبان');
      expect(hits, isNotEmpty);
      expect(Ar.key(Ar.norm(hits.first.entry.term)), 'ثعبان');
      final water = dict.search('الماء');
      expect(Ar.key(Ar.norm(water.first.entry.term)), 'ماء');
    });

    test('everyday words find classical entries', () {
      expect(dict.search('القطة').map((h) => h.entry.key), contains('سنور'));
      expect(dict.search('الأسنان').take(3).map((h) => h.entry.key), contains('سن'));
    });

    test('match positions point into the shown text', () {
      for (final h in dict.search('الذهب').take(10)) {
        if (h.at < 0) continue;
        expect(Ar.norm(h.entry.text.substring(h.at, h.at + h.len)), contains('ذهب'));
      }
    });

    test('short words match whole words only', () {
      for (final h in dict.search('دم').take(20)) {
        expect(h.entry.nTerm.contains('قدم') && !h.entry.nTerm.contains('دم '), isFalse);
      }
    });

    test('unknown words return nothing', () {
      expect(dict.search('ببببببب'), isEmpty);
      expect(dict.search('   '), isEmpty);
    });

    test('symbols are found in a written dream, in order', () {
      final s = dict.symbolsIn('رأيت ثعباناً أسود في بيتي ثم سقطت أسناني وأنا أبكي');
      final keys = s.map((e) => e.key).toList();
      expect(keys.first, 'ثعبان');
      expect(keys, containsAll(['بيت', 'سن']));
      expect(s.length, lessThanOrEqualTo(6));
    });

    test('excerpt stays short and on topic', () {
      final e = dict.search('شمس').first.entry;
      final ex = DreamDictionary.excerpt(e, 'رأيت الشمس تطلع من المغرب');
      expect(ex.length, lessThanOrEqualTo(800));
      expect(ex, isNotEmpty);
    });

    test('refs round-trip', () {
      final e = dict.entries[100];
      expect(dict.byRef(e.ref), same(e));
    });
  });

  group('interpreter', () {
    test('prompt carries the dream, the profile and the passages', () {
      final i = Interpreter(FakeAi(''));
      final syms = dict.symbolsIn('رأيت خاتما من ذهب على شاطئ البحر');
      final m = i.messages(dream: 'رأيت خاتما من ذهب على شاطئ البحر', symbols: syms, gender: 'f', status: 'married', lang: 'ar');
      expect(m.first['content'], contains('Ibn Sirin'));
      expect(m.last['content'], contains('خاتما'));
      expect(m.last['content'], contains('امرأة'));
      expect(m.last['content'], contains(syms.first.term));
    });

    test('parses fenced JSON', () {
      final r = Interpreter.parse(goodAnswer);
      expect(r.summary, startsWith('رؤيا خير'));
      expect(r.symbols.length, 2);
      expect(r.disturbing, isFalse);
      expect(DreamReading.fromJson(r.toJson()).symbols.last.symbol, 'البحر');
    });

    test('prose answers become the summary', () {
      expect(Interpreter.parse('**قد يدل** على خير.').summary, 'قد يدل على خير.');
    });

    test('empty answers are errors', () {
      expect(() => Interpreter.parse('  '), throwsA(isA<AiException>()));
    });
  });

  group('state', () {
    test('journal, favourites and recent persist', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final a = AppState(prefs);
      a.saveDream(DreamRecord(id: 1, at: DateTime(2026, 1, 1), text: 'حلم أول'));
      a.saveDream(DreamRecord(
          id: 2, at: DateTime(2026, 2, 1), text: 'حلم ثان', reading: Interpreter.parse(goodAnswer)));
      a.toggleFavorite('0:ثعبان');
      for (var i = 0; i < 12; i++) {
        a.addRecent('كلمة $i');
      }
      a.addRecent('كلمة 3');
      final b = AppState(prefs);
      expect(b.journal.map((r) => r.id), [2, 1]);
      expect(b.journal.first.reading!.symbols.length, 2);
      expect(b.favorites, ['0:ثعبان']);
      expect(b.recent.length, AppState.maxRecent);
      expect(b.recent.first, 'كلمة 3');
      b.deleteDream(1);
      expect(AppState(prefs).journal.length, 1);
    });

    test('review is asked only under the rules', () {
      final now = DateTime(2026, 6, 1);
      expect(StorePrompts.reviewAllowed(launches: 2, first: DateTime(2026, 1, 1), now: now), isFalse);
      expect(StorePrompts.reviewAllowed(launches: 5, first: DateTime(2026, 1, 1), now: now), isTrue);
      expect(StorePrompts.reviewAllowed(launches: 5, first: DateTime(2026, 1, 1), last: DateTime(2026, 5, 1), now: now), isFalse);
    });
  });

  group('app', () {
    Future<(AppState, FakeAi)> pump(WidgetTester tester, {String lang = 'ar'}) async {
      SharedPreferences.setMockInitialValues({'lang': lang});
      final prefs = await SharedPreferences.getInstance();
      final app = AppState(prefs);
      final ai = FakeAi(goodAnswer);
      await tester.binding.setSurfaceSize(const Size(420, 900));
      await tester.pumpWidget(DreamsRoot(
        app: app,
        dict: DictionaryStore.ready(dict),
        interpreter: Interpreter(ai),
        checkUpdates: false,
      ));
      await tester.pumpAndSettle();
      return (app, ai);
    }

    testWidgets('search shows ranked results and opens an entry', (tester) async {
      await pump(tester);
      expect(find.text('تفسير الأحلام'), findsWidgets);
      await tester.enterText(find.byKey(const Key('search-field')), 'ثعبان');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.textContaining('نتيجة'), findsOneWidget);
      await tester.tap(find.text('ثعبان').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('fav-btn')), findsOneWidget);
      await tester.tap(find.byKey(const Key('fav-btn')));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    });

    testWidgets('interpreting a dream shows the reading and saves it', (tester) async {
      final (app, ai) = await pump(tester);
      await tester.tap(find.text('فسّر حلمي').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('dream-field')), 'رأيت خاتما من ذهب على شاطئ البحر');
      await tester.tap(find.text('امرأة'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('interpret-btn')));
      await tester.tap(find.byKey(const Key('interpret-btn')));
      await tester.pumpAndSettle();
      expect(ai.calls.length, 1);
      expect(find.byKey(const Key('reading-card')), findsOneWidget);
      expect(find.byKey(const Key('report-btn')), findsOneWidget);
      expect(app.journal.length, 1);
      expect(app.journal.first.reading, isNotNull);
      expect(app.profile.gender, 'f');
      await tester.tap(find.text('أحلامي').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('رأيت خاتما'), findsOneWidget);
    });

    testWidgets('offline shows the book passages and still saves the dream', (tester) async {
      final (app, ai) = await pump(tester);
      ai.error = AiException(offline: true);
      await tester.tap(find.text('فسّر حلمي').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('dream-field')), 'رأيت المطر ينزل على بيتي');
      await tester.ensureVisible(find.byKey(const Key('interpret-btn')));
      await tester.tap(find.byKey(const Key('interpret-btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('لا يوجد اتصال'), findsOneWidget);
      expect(app.journal.single.reading, isNull);
      await tester.dragUntilVisible(
          find.text('إعادة المحاولة'), find.byKey(const Key('interpret-list')), const Offset(0, -300));
      expect(find.text('إعادة المحاولة'), findsOneWidget);
    });

    testWidgets('too short a dream is refused', (tester) async {
      final (_, ai) = await pump(tester);
      await tester.tap(find.text('فسّر حلمي').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('dream-field')), 'ثعبان');
      await tester.ensureVisible(find.byKey(const Key('interpret-btn')));
      await tester.tap(find.byKey(const Key('interpret-btn')));
      await tester.pump();
      expect(ai.calls, isEmpty);
      expect(find.textContaining('اكتب حلمك أولاً'), findsOneWidget);
    });

    testWidgets('index lists letters and opens a letter', (tester) async {
      await pump(tester);
      await tester.tap(find.text('الفهرس').last);
      await tester.pumpAndSettle();
      expect(find.text('ث'), findsOneWidget);
      await tester.tap(find.text('ث'));
      await tester.pumpAndSettle();
      expect(find.text('الثاء'), findsOneWidget);
    });

    testWidgets('english interface', (tester) async {
      await pump(tester, lang: 'en');
      expect(find.text('Islamic Dream Meanings'), findsOneWidget);
      expect(find.text('Journal'), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings-btn')));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
      await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();
      expect(find.text('الإعدادات'), findsOneWidget);
    });
  });
}
