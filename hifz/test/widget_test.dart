import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/ear/ear.dart';
import 'package:hifz/ear/match.dart';
import 'package:hifz/l10n/strings.dart';
import 'package:hifz/main.dart';
import 'package:hifz/quran/quran.dart';
import 'package:hifz/screens/recital_screen.dart';
import 'package:hifz/screens/start.dart';
import 'package:hifz/state/app_state.dart';
import 'package:hifz/state/memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_ear.dart';

Future<void> loadFonts() async {
  final plex = FontLoader('Plex');
  for (final w in ['Regular', 'SemiBold', 'Bold']) {
    plex.addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-$w.ttf'));
  }
  await plex.load();
  await (FontLoader('AmiriQuran')..addFont(rootBundle.load('assets/fonts/AmiriQuran-Regular.ttf'))).load();
}

final quran = readQuran();

Future<(AppState, FakeEar)> open(WidgetTester tester, String lang, {FakeEar? ear, bool model = true, Size size = const Size(1080, 2340), Memory? memory, Map<String, Object> prefs = const {}}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'lang': lang, 'theme': 1, ...prefs});
  final e = ear ?? FakeEar();
  final app = AppState(prefs: await SharedPreferences.getInstance(), quran: quran, memory: memory ?? Memory(), ear: e, model: ReadyModel(have: model), vocab: e.vocab, now: () => DateTime(2026, 12, 30, 9));
  await tester.pumpWidget(RecallRoot(app: app, checkUpdates: false));
  await tester.pump();
  return (app, e);
}

/// Lets the pretend reciter speak.
Future<void> speak(WidgetTester tester, FakeEar ear, List<String> words) async {
  for (final p in ear.pieces(ear.voice(words))) {
    ear.send(p);
    await tester.pump(const Duration(milliseconds: 20));
  }
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(loadFonts);

  for (final lang in appLangs) {
    testWidgets('$lang: first recitation from the first screen to the saved result', (tester) async {
      final (app, ear) = await open(tester, lang);
      await tester.tap(find.byKey(const Key('lead-go')));
      await tester.pumpAndSettle(const Duration(milliseconds: 50));
      expect(find.byType(RecitalScreen), findsOneWidget);
      final t = RangeText(quran, app.lastRange!);
      expect(t.range, const Range(1, 1, 7));
      await speak(tester, ear, sayings(t, skip: {9}));
      await tester.tap(find.byKey(const Key('finish')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('result-title')), findsOneWidget);
      expect(find.text(tx(lang, 'r_some')), findsOneWidget);
      expect(app.memory.slips.length, 1);
      expect(app.memory.heldCount, 6);

      // he says the machine is wrong: the slip goes away everywhere
      await tester.ensureVisible(find.byKey(const ValueKey('w9')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('w9')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('word-right')));
      await tester.pumpAndSettle();
      expect(app.memory.slips, isEmpty);
      expect(app.memory.heldCount, 7);
      expect(app.memory.sessions.length, 1);
      expect(find.text(tx(lang, 'r_all')), findsOneWidget);

      await tester.tap(find.byKey(const Key('done')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lead')), findsOneWidget);
      expect(app.nextRange!.s, 2, reason: 'goes on to the next verses');
      expect(tester.takeException(), isNull);
    });

    testWidgets('$lang: every screen fits a small phone with large text', (tester) async {
      final m = Memory(), t = RangeText(quran, const Range(2, 255, 257));
      m.take(t, [for (var i = 0; i < t.length; i++) i % 9 == 4 ? Mark.miss : Mark.ok], today: 20000);
      final (app, _) = await open(tester, lang, size: const Size(880, 1760), memory: m, prefs: {'size': 40.0, 'rem_on': true});
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      for (final icon in [Icons.event_repeat_outlined, Icons.edit_note_outlined]) {
        await tester.tap(find.byIcon(icon));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byKey(const Key('settings')));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -2500));
      await tester.pumpAndSettle();
      expect(find.text(tx(lang, 'version', {'v': '1.0.0'})), findsOneWidget);
      expect(tester.takeException(), isNull);
      app.setLang(lang == 'ar' ? 'en' : 'ar');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('search, choosing verses and the longest recitation', (tester) async {
    await open(tester, 'ar');
    await tester.enterText(find.byKey(const Key('search')), 'كهف');
    await tester.pump();
    expect(find.byKey(const Key('sura-18')), findsOneWidget);
    expect(find.byKey(const Key('sura-2')), findsNothing);
    await tester.enterText(find.byKey(const Key('search')), 'mulk');
    await tester.pump();
    await tester.tap(find.byKey(const Key('sura-67')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sheet-go')), findsOneWidget);
    await tester.tap(find.text('السورة كاملة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('333 كلمة'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sheet-go')));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(RecitalScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('without the file and the microphone the app asks for them first', (tester) async {
    final ear = FakeEar(permission: false, answer: MicAnswer.never);
    final (app, _) = await open(tester, 'ar', ear: ear, model: false);
    await tester.tap(find.byKey(const Key('lead-go')));
    await tester.pumpAndSettle();
    expect(find.byType(PrepareScreen), findsOneWidget);
    expect(find.byKey(const Key('file-get')), findsOneWidget);
    app.model
      ..ready = true
      ..cancel();
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    app.model.notifyListeners();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mic-ask')));
    await tester.pumpAndSettle();
    expect(find.text(tx('ar', 'mic_never')), findsOneWidget);
    ear.permission = true; // allowed from the phone's settings
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(PrepareScreen), findsNothing);
    expect(find.byType(RecitalScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('leaving in the middle asks first, and nothing is saved', (tester) async {
    final (app, ear) = await open(tester, 'en');
    await tester.tap(find.byKey(const Key('lead-go')));
    await tester.pump(const Duration(milliseconds: 600));
    await speak(tester, ear, sayings(RangeText(quran, const Range(1, 1, 7)), until: 6));
    await tester.tap(find.byType(BackButton));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(tx('en', 'leave_title')), findsOneWidget);
    await tester.tap(find.text(tx('en', 'leave')));
    await tester.pumpAndSettle();
    expect(find.byType(RecitalScreen), findsNothing);
    expect(app.memory.sessions, isEmpty);
    expect(ear.screenOn, isFalse);
  });

  test('both languages have the same texts', () => expect(texts['ar']!.keys.toSet(), texts['en']!.keys.toSet()));

  test('the next stretch is always a real range', () async {
    SharedPreferences.setMockInitialValues({});
    final app = AppState(prefs: await SharedPreferences.getInstance(), quran: quran, memory: Memory(), ear: FakeEar(), model: ReadyModel(), vocab: const []);
    var r = const Range(1, 1, 7), n = 0, verses = 7;
    do {
      r = app.after(r);
      expect(r.from <= r.to && r.to <= quran.sura(r.s).count, isTrue, reason: r.code);
      if (r.s != 1) verses += r.count;
      n++;
    } while (r.s != 1 && n < 3000);
    expect(verses, 6236);
  });
}
