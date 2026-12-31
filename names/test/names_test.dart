import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:names/core/arabic.dart';
import 'package:names/data/name_lists.dart';
import 'package:names/data/names.dart';
import 'package:names/l10n/strings.dart';
import 'package:names/main.dart';
import 'package:names/services/ai_service.dart';
import 'package:names/services/name_ai.dart';
import 'package:names/services/store_prompts.dart';
import 'package:names/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeAi implements AiBackend {
  String answer;
  Object? error;
  int calls = 0;
  FakeAi(this.answer);
  @override
  Future<String> complete(List<Map<String, String>> messages, {bool json = false}) async {
    calls++;
    if (error != null) throw error!;
    return answer;
  }
}

final fixture = jsonEncode([
  {'ar': 'محمد', 'en': 'Muhammad', 'g': 'm', 'origin': 'Arabic', 'root': 'ح م د', 'quran': true, 'meaning_ar': 'كثير الخصال المحمودة.', 'meaning_en': 'Praised, praiseworthy.', 'famous_ar': 'النبي محمد ﷺ', 'confident': true},
  {'ar': 'محمود', 'en': 'Mahmoud', 'g': 'm', 'origin': 'Arabic', 'root': 'ح م د', 'quran': true, 'meaning_ar': 'المحمود المثنى عليه.', 'meaning_en': 'Praised.', 'confident': true},
  {'ar': 'نور', 'en': 'Noor', 'g': 'u', 'origin': 'Quranic Arabic', 'root': 'ن و ر', 'quran': true, 'meaning_ar': 'الضياء والنور.', 'meaning_en': 'Light.', 'confident': true},
  {'ar': 'ضياء', 'en': 'Diaa', 'g': 'u', 'origin': 'Arabic', 'root': 'ض و أ', 'quran': true, 'meaning_ar': 'النور الساطع.', 'meaning_en': 'Brightness.', 'confident': true},
  {'ar': 'ليان', 'en': 'Layan', 'g': 'f', 'origin': 'Arabic', 'root': 'ل ي ن', 'quran': false, 'meaning_ar': 'اللين ونعومة العيش.', 'meaning_en': 'Softness, ease of life.', 'confident': true},
  {'ar': 'العنود', 'en': 'Alanoud', 'g': 'f', 'origin': 'Arabic', 'root': 'ع ن د', 'quran': false, 'meaning_ar': 'الناقة التي تبتعد عن القطيع، وتطلق على المرأة المعتزة بنفسها.', 'meaning_en': 'A she-camel that keeps apart; a proud woman.', 'confident': true},
  {'ar': 'عبدالله', 'en': 'Abdullah', 'g': 'm', 'origin': 'Arabic', 'root': 'ع ب د', 'quran': true, 'meaning_ar': 'العابد لله.', 'meaning_en': 'Servant of God.', 'confident': true},
  {'ar': 'ميرا', 'en': 'Mira', 'g': 'f', 'origin': 'other', 'root': '', 'quran': false, 'meaning_ar': '', 'meaning_en': '', 'confident': false},
]);

const aiAnswer = '{"known": true, "ar": "ريتاج", "en": "Ritaj", "g": "f", "origin": "Arabic", "root": "ر ت ج", '
    '"quran": false, "meaning_ar": "الباب العظيم.", "meaning_en": "A great gate.", "famous_ar": ""}';

void main() {
  late NamesDb db;
  setUp(() => db = NamesDb.parse(fixture));

  group('arabic', () {
    test('name keys ignore spaces, hamza forms and the article', () {
      expect(Ar.nameKey('عبد الله'), Ar.nameKey('عبدالله'));
      expect(Ar.nameKey('أحمد'), 'احمد');
      expect(Ar.nameKey('العنود'), 'عنود');
      expect(Ar.letter('إبراهيم'), 'ا');
    });
  });

  group('names db', () {
    test('drops names without a meaning and sorts', () {
      expect(db.names.length, 7);
      expect(db.find('ميرا'), isNull);
      expect(db.find('عبد الله')?.en, 'Abdullah');
      expect(db.find('عنود')?.ar, 'العنود');
    });

    test('search: exact, prefix, english and by meaning', () {
      expect(db.search('محمد').first.name.ar, 'محمد');
      expect(db.search('محم').map((h) => h.name.ar), containsAll(['محمد', 'محمود']));
      expect(db.search('layan').first.name.ar, 'ليان');
      final light = db.search('النور');
      expect(light.any((h) => h.byMeaning && h.name.ar == 'ضياء'), isTrue);
      expect(db.search('محمد', gender: 'f'), isEmpty);
      expect(db.search(''), isEmpty);
    });

    test('filters by letter, gender and Quran', () {
      expect(db.filter(letter: 'م').length, 2);
      expect(db.filter(gender: 'f').map((n) => n.ar), containsAll(['ليان', 'العنود', 'نور']));
      expect(db.filter(quranOnly: true).every((n) => n.quran), isTrue);
    });

    test('name of the day is stable for a date', () {
      expect(db.ofTheDay(DateTime(2026, 12, 3, 8))!.ar, db.ofTheDay(DateTime(2026, 12, 3, 22))!.ar);
    });

    test('bundled data is valid when present', () {
      final f = File('assets/data/names.json');
      final real = NamesDb.parse(f.readAsStringSync());
      expect(real.names.length, greaterThan(1050));
      for (final n in real.names) {
        expect(n.meaningAr.trim(), isNotEmpty, reason: n.ar);
        expect(['m', 'f', 'u'], contains(n.gender));
      }
      expect(real.find('محمد'), isNotNull);
      expect(real.find('فاطمة'), isNotNull);
      final intl = real.filter(intlOnly: true);
      expect(intl.length, greaterThan(100));
      expect(intl.every((n) => !n.isArabic), isTrue);
      expect(real.find('صوفيا')?.en, 'Sofia');
      expect(real.search('sofia').first.name.ar, 'صوفيا');
      // The names people search for most are all there, and a coinage is not called foreign.
      for (final n in ['راكان', 'فهد', 'يزن', 'ريتال', 'لمار', 'زينب', 'حمزة', 'طه', 'هاجر', 'سمية', 'جوري', 'تالين', 'مشاري', 'موضي', 'بلقيس']) {
        expect(real.find(n), isNotNull, reason: n);
      }
      expect(real.find('ريتال')!.isInternational, isFalse);
      expect(originLabel('ar', 'Modern'), 'اسم حديث');
      expect(originLabel('ar', 'Armenian'), 'غير عربي');
      expect(originLabel('ar', 'Kurdish'), 'كردي');
      expect(originLabel('en', 'Slavic'), 'Slavic');
    });
  });

  group('lists and pairs', () {
    final real = NamesDb.parse(File('assets/data/names.json').readAsStringSync());

    test('every ready list has enough names and nothing picked is missing', () {
      expect(nameLists.map((l) => l.id).toSet().length, nameLists.length);
      for (final l in nameLists) {
        expect(l.of(real).length, greaterThanOrEqualTo(8), reason: l.id);
        for (final p in l.picked) {
          expect(real.find(p), isNotNull, reason: '${l.id}: $p');
        }
      }
      NameList list(String id) => nameLists.firstWhere((l) => l.id == id);
      List<String> of(String id, {String g = ''}) => [for (final n in list(id).of(real, gender: g)) n.ar];
      expect(of('three').every((n) => Ar.nameKey(n).length == 3), isTrue);
      expect(of('moon'), containsAll(['بدر', 'هلال', 'قمر', 'تولين']));
      expect(of('gazelle'), containsAll(['ريم', 'رشا']));
      // "ورد في القرآن" is not a flower, and an unconfirmed meaning does not count.
      expect(of('flowers'), containsAll(['ورد', 'وردة', 'ياسمين']));
      for (final n in ['رعد', 'إسراء', 'راما', 'أوراد']) {
        expect(of('flowers'), isNot(contains(n)));
      }
      expect(of('jewels'), isNot(contains('لمار')));
      expect(of('modern', g: 'm'), isNot(contains('ليان')));
      expect(of('lion', g: 'f'), isNot(contains('ليث')));
    });

    test('names that go with a sibling share its sound', () {
      List<String> top(String n, String g, [int k = 12]) => [for (final p in pairsFor(real, n, gender: g).take(k)) p.name.ar];
      expect(top('سلطان', 'm', 3), containsAll(['سلمان', 'عثمان']));
      expect(top('حلا', 'f', 2), containsAll(['غلا', 'هلا']));
      expect(top('ديم', 'f'), contains('ريم'));
      expect(pairsFor(real, 'محمد', gender: 'm').first.reasons, containsAll([PairReason.rhyme, PairReason.root]));
      // A name outside the list still finds company; the name itself is never suggested.
      expect(pairsFor(real, 'زبلاط'), isNotEmpty);
      expect(top('زياد', '', 40), isNot(contains('زياد')));
      expect(pairsFor(real, 'سعد', gender: 'f').every((p) => p.name.isFemale), isTrue);
      expect(pairsFor(real, 'س'), isEmpty);
    });
  });

  group('ai', () {
    test('known names are parsed and marked as AI', () async {
      final n = await NameAi(FakeAi(aiAnswer)).lookup('ريتاج');
      expect(n!.fromAi, isTrue);
      expect(n.gender, 'f');
      expect(n.meaningAr, 'الباب العظيم.');
    });
    test('unknown names return null', () async {
      expect(await NameAi(FakeAi('{"known": false}')).lookup('ززز'), isNull);
    });
    test('garbage is an error', () {
      expect(NameAi(FakeAi('hello')).lookup('x'), throwsA(isA<AiException>()));
    });
  });

  group('state', () {
    test('favourites, recent and AI names persist', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final a = AppState(prefs);
      a.toggleFavorite('ليان');
      a.toggleFavorite('محمد');
      a.toggleFavorite('ليان');
      a.addRecent('نور');
      a.rememberAi(NameEntry.fromJson(jsonDecode(aiAnswer) as Map<String, dynamic>, fromAi: true));
      final b = AppState(prefs);
      expect(b.favorites, ['محمد']);
      expect(b.recent, ['نور']);
      expect(b.aiNames[Ar.nameKey('ريتاج')]!.fromAi, isTrue);
    });

    test('review rules', () {
      expect(StorePrompts.reviewAllowed(launches: 5, first: DateTime(2026, 1, 1), now: DateTime(2026, 3, 1)), isTrue);
      expect(StorePrompts.reviewAllowed(launches: 1, first: DateTime(2026, 1, 1), now: DateTime(2026, 3, 1)), isFalse);
    });
  });

  group('app', () {
    Future<(AppState, FakeAi)> pump(WidgetTester tester, {String lang = 'ar'}) async {
      SharedPreferences.setMockInitialValues({'lang': lang});
      final app = AppState(await SharedPreferences.getInstance());
      final ai = FakeAi(aiAnswer);
      await tester.binding.setSurfaceSize(const Size(420, 900));
      await tester.pumpWidget(NamesRoot(app: app, names: NamesStore.ready(db), ai: NameAi(ai), checkUpdates: false));
      await tester.pumpAndSettle();
      return (app, ai);
    }

    testWidgets('search opens a name and favourites it', (tester) async {
      final (app, _) = await pump(tester);
      expect(find.text('اسم اليوم'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('search-field')), 'ليان');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ask-ai')), findsNothing);
      await tester.tap(find.text('ليان').last);
      await tester.pumpAndSettle();
      expect(find.text('اللين ونعومة العيش.'), findsWidgets);
      await tester.tap(find.byKey(const Key('fav-btn')));
      await tester.pumpAndSettle();
      expect(app.favorites, ['ليان']);
    });

    testWidgets('missing name is explained by AI and cached', (tester) async {
      final (app, ai) = await pump(tester);
      await tester.enterText(find.byKey(const Key('search-field')), 'ريتاج');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ask-ai')));
      await tester.pumpAndSettle();
      expect(ai.calls, 1);
      expect(find.text('الباب العظيم.'), findsWidgets);
      expect(find.textContaining('كتبه الذكاء الاصطناعي'), findsOneWidget);
      expect(app.aiNames, isNotEmpty);
    });

    testWidgets('AI says unknown', (tester) async {
      final (_, ai) = await pump(tester);
      ai.answer = '{"known": false}';
      await tester.enterText(find.byKey(const Key('search-field')), 'ززززز');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ask-ai')));
      await tester.pumpAndSettle();
      expect(find.textContaining('لم يتعرّف'), findsOneWidget);
    });

    testWidgets('browse by letter, suggest and favourites tabs', (tester) async {
      final (app, _) = await pump(tester);
      await tester.tap(find.text('الأسماء').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('م'));
      await tester.pumpAndSettle();
      expect(find.text('محمود'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('اقترح لي').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('list-prophets')));
      await tester.pumpAndSettle();
      expect(find.text('محمد'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open-match')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('match-field')), 'محمد');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('محمود'), findsOneWidget);
      expect(find.textContaining('نفس الجذر'), findsWidgets);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byKey(const Key('suggest-btn')), 200, scrollable: find.byType(Scrollable).last);
      await tester.tap(find.byKey(const Key('suggest-btn')));
      await tester.pumpAndSettle();
      expect(find.text('غيره'), findsOneWidget);
      app.toggleFavorite('نور');
      await tester.tap(find.text('المفضلة').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('share-list')), findsOneWidget);
    });

    testWidgets('the rating card shows after a few names and goes away for good', (tester) async {
      final (_, _) = await pump(tester);
      StorePrompts.card.value = true;
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rate-card')), findsOneWidget);
      await tester.tap(find.byKey(const Key('rate-later')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rate-card')), findsNothing);
      StorePrompts.cardAfter = 3;
      expect(StorePrompts.cardAllowed(wins: 2, done: false), isFalse);
      expect(StorePrompts.cardAllowed(wins: 3, done: false), isTrue);
      expect(StorePrompts.cardAllowed(wins: 9, done: true), isFalse);
    });

    testWidgets('english interface', (tester) async {
      await pump(tester, lang: 'en');
      expect(find.text('Arabic Name Meanings'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('search-field')), 'muham');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Praised, praiseworthy.'), findsOneWidget);
    });
  });
}
