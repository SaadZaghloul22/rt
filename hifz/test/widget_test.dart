import 'dart:async';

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
import 'package:hifz/widgets/passage_view.dart';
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

Future<(AppState, FakeEar)> open(WidgetTester tester, String lang, {FakeEar? ear, Size size = const Size(1080, 2340), Memory? memory, Map<String, Object> prefs = const {}}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'lang': lang, 'theme': 1, ...prefs});
  final e = ear ?? FakeEar();
  final app = AppState(prefs: await SharedPreferences.getInstance(), quran: quran, memory: memory ?? Memory(), ear: e, vocab: e.vocab, now: () => DateTime(2026, 12, 30, 9));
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

/// The index of the Quran, made in the test's own time.
Future<void> warm(WidgetTester tester, AppState app) async {
  var ready = false;
  app.finder.then((_) => ready = true);
  for (var i = 0; i < 300 && !ready; i++) {
    await tester.pump(const Duration(milliseconds: 1));
  }
  expect(ready, isTrue);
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
      expect(find.text(tx(lang, 'version', {'v': '1.2.1'})), findsOneWidget);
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

  testWidgets('without the microphone the app asks for it first', (tester) async {
    final ear = FakeEar(permission: false, answer: MicAnswer.never);
    await open(tester, 'ar', ear: ear);
    await tester.tap(find.byKey(const Key('lead-go')));
    await tester.pumpAndSettle();
    expect(find.byType(PrepareScreen), findsOneWidget);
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

  testWidgets('show surah: the whole sura stands there, and what is read does not count as memorized', (tester) async {
    final (app, ear) = await open(tester, 'ar', prefs: {'last': '67:13:18'});
    startRecital(tester.element(find.byKey(const Key('lead'))), const Range(67, 13, 18));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    final t = RangeText(quran, const Range(67, 13, 18));
    await speak(tester, ear, sayings(t, until: 9));
    expect(find.byType(RestVerse), findsNothing);
    final y = tester.getTopLeft(find.byKey(const ValueKey('w0'))).dy;
    await tester.tap(find.byKey(const Key('look')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getTopLeft(find.byKey(const ValueKey('w0'))).dy, y, reason: 'the passage does not jump');
    expect(tester.widget<IconButton>(find.byKey(const Key('hint'))).onPressed, isNull, reason: 'nothing to hint at');
    final list = find.byType(CustomScrollView).last;
    await tester.fling(list, const Offset(0, 4000), 6000);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byWidgetPredicate((w) => w is RestVerse && w.ayah == 1), findsOneWidget);
    await tester.fling(list, const Offset(0, -9000), 9000);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byWidgetPredicate((w) => w is RestVerse && w.ayah == 30), findsOneWidget);
    await speak(tester, ear, _from(t, 9));
    await tester.tap(find.byKey(const Key('look')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RestVerse), findsNothing);
    await tester.tap(find.byKey(const Key('finish')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('seen-note')), findsOneWidget);
    expect(app.memory.held(67, 13), isTrue, reason: 'recited before he looked');
    expect([for (var a = 15; a <= 18; a++) app.memory.held(67, a)], everyElement(isFalse));
    expect(tester.takeException(), isNull);
  });

  testWidgets('from sura to sura without the list', (tester) async {
    final (app, ear) = await open(tester, 'ar', prefs: {'last': '112:1:4'});
    startRecital(tester.element(find.byKey(const Key('lead'))), const Range(112, 1, 4));
    Future<void> wait() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    String name() => tester.widget<Text>(find.byKey(const Key('passage-name'))).data!;
    await wait();
    expect(name(), app.rangeText(const Range(112, 1, 4)));
    await tester.tap(find.byKey(const Key('prev_sura'))); // nothing said yet: it just turns
    await wait();
    expect(name(), app.rangeText(const Range(111, 1, 5)));
    await tester.fling(find.byType(CustomScrollView).last, const Offset(300, 0), 1500); // a swipe does the same
    await wait();
    expect(name(), app.rangeText(const Range(112, 1, 4)));
    expect(app.memory.sessions, isEmpty);

    await speak(tester, ear, sayings(RangeText(quran, const Range(112, 1, 4))));
    await tester.tap(find.byKey(const Key('next_sura')));
    await wait();
    expect(name(), app.rangeText(const Range(113, 1, 5)));
    expect(app.memory.heldIn(const Range(112, 1, 4)), 4, reason: 'saved on the way');
    expect(find.textContaining(tx('ar', 'moved', {'r': app.rangeText(const Range(112, 1, 4)), 'g': 15, 'n': 15})), findsOneWidget);
    expect(ear.screenOn, isTrue);

    await speak(tester, ear, sayings(RangeText(quran, const Range(113, 1, 5)), skip: {4}));
    await tester.tap(find.byKey(const Key('finish')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('next')));
    await wait();
    expect(name(), app.rangeText(const Range(114, 1, 6)));
    expect(app.memory.sessions.length, 2);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the sheet turns to the next sura too', (tester) async {
    await open(tester, 'ar');
    await tester.enterText(find.byKey(const Key('search')), 'mulk');
    await tester.pump();
    await tester.tap(find.byKey(const Key('sura-67')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sheet-next_sura')));
    await tester.pumpAndSettle();
    String name() => tester.widget<Text>(find.byKey(const Key('sheet-name'))).data!;
    expect(name(), quran.sura(68).ar);

    await tester.tap(find.byKey(const Key('sheet-name')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pick-70')));
    await tester.pumpAndSettle();
    expect(name(), quran.sura(70).ar);
    await tester.tap(find.byKey(const Key('sheet-from')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pick-44')), findsNothing, reason: 'only the rows on the screen are made');
    await tester.tap(find.byKey(const Key('pick-5')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('sheet-from')), matching: find.text('5')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('turning to another sura never waits for the marks, and they are saved all the same', (tester) async {
    final (app, ear) = await open(tester, 'ar', prefs: {'last': '112:1:4'});
    startRecital(tester.element(find.byKey(const Key('lead'))), const Range(112, 1, 4));
    Future<void> wait() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    String name() => tester.widget<Text>(find.byKey(const Key('passage-name'))).data!;
    await wait();
    await speak(tester, ear, sayings(RangeText(quran, const Range(112, 1, 4)), skip: {5}));
    final slow = ear.busy = Completer<void>(); // the place of the slip is heard once more before the marks
    await tester.tap(find.byKey(const Key('next_sura')));
    await tester.pump();
    expect(name(), app.rangeText(const Range(113, 1, 5)), reason: 'in the very next frame');
    expect(ear.screenOn, isTrue);
    await wait();
    expect(app.memory.sessions, isEmpty, reason: 'the phone is still marking');
    await tester.tap(find.byKey(const Key('next_sura')));
    await tester.pump();
    expect(name(), app.rangeText(const Range(114, 1, 6)));
    await wait();
    await tester.tap(find.byType(BackButton));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(tx('ar', 'leave')));
    await tester.pumpAndSettle();
    expect(find.byType(RecitalScreen), findsNothing);
    ear.busy = null;
    slow.complete();
    await wait();
    expect(app.memory.heldIn(const Range(112, 1, 4)), 3, reason: 'saved although he has left');
    expect(app.memory.sessions.length, 1);
    expect(ear.screenOn, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('after pressing finish he may still go on, and the microphone stays with the new sura', (tester) async {
    final (app, ear) = await open(tester, 'ar', prefs: {'last': '112:1:4'});
    startRecital(tester.element(find.byKey(const Key('lead'))), const Range(112, 1, 4));
    Future<void> wait() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await wait();
    await speak(tester, ear, sayings(RangeText(quran, const Range(112, 1, 4)), skip: {5}));
    final slow = ear.busy = Completer<void>();
    await tester.tap(find.byKey(const Key('finish')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('next_sura')));
    await tester.pump();
    ear.busy = null;
    slow.complete();
    await wait();
    expect(app.memory.sessions.length, 1);
    expect(app.memory.slips.length, 1);
    expect(ear.screenOn, isTrue);
    await speak(tester, ear, sayings(RangeText(quran, const Range(113, 1, 5))));
    await tester.tap(find.byKey(const Key('finish')));
    await tester.pumpAndSettle();
    expect(find.text(tx('ar', 'r_all')), findsOneWidget);
    expect(app.memory.sessions.length, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long passage: a screenful at once, every word a moment later', (tester) async {
    await open(tester, 'ar', prefs: {'hide': false});
    startRecital(tester.element(find.byKey(const Key('lead'))), const Range(67, 1, 30));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    final all = RangeText(quran, const Range(67, 1, 30)).length;
    int words() => find.byWidgetPredicate((w) => w.key is ValueKey<String> && RegExp(r'^w\d+$').hasMatch((w.key! as ValueKey<String>).value), skipOffstage: false).evaluate().length;
    expect(words(), inInclusiveRange(60, 200));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(words(), all);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  Future<void> tenths(WidgetTester tester, [int n = 12]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final lang in appLangs) {
    testWidgets('$lang: pause and go on, also by himself when the app goes to the background', (tester) async {
      final (app, ear) = await open(tester, lang, prefs: {'last': '67:1:5'});
      startRecital(tester.element(find.byKey(const Key('lead'))), const Range(67, 1, 5));
      await tenths(tester);
      String line() => tester.widget<Text>(find.byKey(const Key('line'))).data!;
      final t = RangeText(quran, const Range(67, 1, 5));
      await speak(tester, ear, sayings(t, until: 12));
      await tester.tap(find.byKey(const Key('pause')));
      await tenths(tester, 3);
      expect(line(), tx(lang, 'paused'));
      expect(ear.screenOn, isFalse, reason: 'the microphone is closed and the phone may sleep');
      for (var i = 0; i < 12; i++) {
        expect(tester.widget<PassageView>(find.byType(PassageView)).marks[i].value.good, isTrue, reason: 'word $i was said before the pause');
      }
      expect(app.memory.sessions, isEmpty);
      await tester.tap(find.byKey(const Key('resume')));
      await tenths(tester, 3);
      expect(ear.screenOn, isTrue);
      await speak(tester, ear, _from(t, 12).take(12).toList());

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect(app.memory.sessions.length, 1, reason: 'kept in case he does not come back');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tenths(tester, 3);
      expect(line(), tx(lang, 'paused'));
      await tester.tap(find.byKey(const Key('resume')));
      await tenths(tester, 3);
      await speak(tester, ear, _from(t, 22));
      await tester.tap(find.byKey(const Key('finish')));
      await tester.pumpAndSettle();
      expect(find.text(tx(lang, 'r_all')), findsOneWidget);
      expect(app.memory.sessions.single.good, t.length);
      expect(app.memory.heldIn(const Range(67, 1, 5)), 5);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('leaving after a pause in the background keeps nothing', (tester) async {
    final (app, ear) = await open(tester, 'en', prefs: {'last': '112:1:4'});
    startRecital(tester.element(find.byKey(const Key('lead'))), const Range(112, 1, 4));
    await tenths(tester);
    await speak(tester, ear, sayings(RangeText(quran, const Range(112, 1, 4)), until: 9));
    for (final s in const [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tenths(tester, 3);
    expect(app.memory.sessions.length, 1);
    await tester.tap(find.byType(BackButton));
    await tenths(tester, 4);
    await tester.tap(find.text(tx('en', 'leave')));
    await tester.pumpAndSettle();
    expect(app.memory.sessions, isEmpty);
    expect(find.byType(RecitalScreen), findsNothing);
  });

  testWidgets('the longest sura: chosen whole, only what is near the screen is made, and looking far away is no harm', (tester) async {
    final (app, ear) = await open(tester, 'ar');
    await tester.enterText(find.byKey(const Key('search')), 'baqara');
    await tester.pump();
    await tester.tap(find.byKey(const Key('sura-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('السورة كاملة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sheet-go')));
    await tenths(tester);
    final t = RangeText(quran, const Range(2, 1, 286));
    int words() => find.byWidgetPredicate((w) => w.key is ValueKey<String> && RegExp(r'^w\d+$').hasMatch((w.key! as ValueKey<String>).value), skipOffstage: false).evaluate().length;
    expect(words(), inInclusiveRange(60, 600));
    await speak(tester, ear, sayings(t, until: 30));
    await tester.tap(find.byKey(const Key('look')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.fling(find.byType(CustomScrollView).last, const Offset(0, -9000), 30000);
    await tenths(tester, 30);
    expect(find.byKey(const ValueKey('w5')), findsNothing, reason: 'far away');
    await speak(tester, ear, [for (var i = 30; i < 60; i++) ...[t.passage.forms[i].last, if (i % 5 == 4) '|']]);
    await tenths(tester);
    expect(find.byKey(const ValueKey('w55')).hitTestable(), findsOneWidget, reason: 'back where he recites');
    await tester.tap(find.byKey(const Key('finish')));
    await tester.pumpAndSettle();
    expect(app.memory.sessions.single.said, 60);
    expect(find.textContaining(tx('ar', 'r_left', {'n': t.length - 60}), findRichText: true), findsOneWidget);
    await tester.fling(find.byType(ListView).last, const Offset(0, -3000), 9000);
    await tester.pumpAndSettle();
    expect(words(), lessThan(700));
    expect(app.nextRange!.to, 286);
    expect(app.nextRange!.from, 5, reason: 'goes on from the first verse he did not say by heart');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a correction reaches the right recitation when another was saved after it', (tester) async {
    final (app, _) = await open(tester, 'ar');
    final a = RangeText(quran, const Range(112, 1, 4)), b = RangeText(quran, const Range(113, 1, 5));
    List<Mark> marks(RangeText t, int? bad) => [for (var i = 0; i < t.length; i++) i == bad ? Mark.bad : Mark.ok];
    app.record(a, marks(a, 3), {});
    app.record(b, marks(b, 2), {});
    expect(app.memory.slips.length, 2);
    app.record(a, marks(a, null), {});
    expect(app.memory.slips.keys.single, startsWith('113:'));
    expect(app.memory.sessions.length, 2);
    expect(app.memory.heldIn(const Range(112, 1, 4)), 4);
    app.record(b, marks(b, null), {});
    expect(app.memory.slips, isEmpty);
    expect(app.memory.sessions.length, 2);
    app.forget(a);
    expect(app.memory.sessions.single.range, const Range(113, 1, 5));
  });

  Future<void> wait(WidgetTester tester, [int tenths = 12]) async {
    for (var i = 0; i < tenths; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final lang in appLangs) {
    testWidgets('$lang: a slip shakes the phone, and a word said right after that stays in the slips', (tester) async {
      final (app, ear) = await open(tester, lang, prefs: {'last': '67:1:5'});
      startRecital(tester.element(find.byKey(const Key('lead'))), const Range(67, 1, 5));
      await wait(tester);
      final t = RangeText(quran, const Range(67, 1, 5));
      await speak(tester, ear, sayings(t, until: 20, skip: {7}));
      expect(ear.alerts, 1);
      await speak(tester, ear, [for (var i = 5; i < 20; i++) t.passage.forms[i].last, '|']); // he goes back and says it
      await speak(tester, ear, _from(t, 20));
      expect(ear.alerts, 1);
      await tester.tap(find.byKey(const Key('finish')));
      await tester.pumpAndSettle();
      expect(find.textContaining(tx(lang, 'r_mended', {'n': 1})), findsOneWidget);
      expect(app.memory.slips.length, 1);
      await tester.ensureVisible(find.byKey(const ValueKey('w7')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('w7')));
      await tester.pumpAndSettle();
      expect(find.text(tx(lang, 'w_mended')), findsOneWidget);
      await tester.tap(find.byKey(const Key('word-right')));
      await tester.pumpAndSettle();
      expect(app.memory.slips, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$lang: the test from the first screen to the result', (tester) async {
      final (app, ear) = await open(tester, lang, prefs: {'quiz_from': 67, 'quiz_to': 70});
      await warm(tester, app);
      await tester.tap(find.byKey(const Key('go_quiz')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quiz-go')));
      await wait(tester);
      String word(String key) => tester.widget<Text>(find.byKey(Key(key))).data!;
      for (var n = 1; n <= 5; n++) {
        expect(word('q-of'), tx(lang, 'q_of', {'a': n, 'b': 5}));
        final v = tester.widget<PassageView>(find.byType(PassageView)), t = v.text, given = [for (var i = 0; i < t.length; i++) if (!v.cover!(i)) i].length;
        expect(given, inInclusiveRange(3, 8));
        if (n == 1) await speak(tester, ear, _from(t, given)); // right, and it ends by itself
        if (n == 2) await speak(tester, ear, _from(t, 0)); // says the question too
        if (n == 3) {
          await tester.tap(find.byKey(const Key('q-hint')));
          await speak(tester, ear, _from(t, given));
        }
        if (n == 4) await speak(tester, ear, [for (var i = given; i < t.length; i++) if (i != t.length - 3) t.passage.forms[i].last, '|', '|']);
        if (n == 5) await tester.tap(find.byKey(const Key('q-unknown')));
        await wait(tester, 30);
        expect(word('grade'), tx(lang, const ['q_right', 'q_right', 'q_hint', 'q_wrong', 'q_gave'][n - 1]), reason: 'question $n ${t.range.code}');
        if (n == 5) expect(app.memory.dueCount(app.today + 1), greaterThan(0));
        await tester.tap(find.byKey(const Key('q-next')));
        await wait(tester);
      }
      expect(word('score'), tx(lang, 'q_score', {'a': 2, 'b': 5}));
      await tester.tap(find.byKey(const Key('quiz-again')));
      await wait(tester);
      expect(word('q-of'), tx(lang, 'q_of', {'a': 1, 'b': 5}));
      await tester.tap(find.byType(BackButton));
      await wait(tester, 5);
      await tester.tap(find.text(tx(lang, 'quit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lead')), findsOneWidget);
      expect(ear.screenOn, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$lang: learning a short sura, leaving and going on', (tester) async {
      final (app, ear) = await open(tester, lang, prefs: {'last': '112:1:4'});
      await tester.tap(find.byKey(const Key('go_learn')));
      await tester.pumpAndSettle();
      expect(app.newRange, const Range(112, 1, 4));
      await tester.tap(find.byKey(const Key('sheet-go')));
      await wait(tester);
      final t = RangeText(quran, const Range(112, 1, 4));
      String rung() => tester.widget<Text>(find.byKey(const Key('rung'))).data!;
      List<String> say(int from, int to) => [for (var i = from; i < to; i++) t.passage.forms[i].last, '|', '|'];
      expect(rung(), tx(lang, 'do_read'));
      for (final (name, times) in const [('do_read', 3), ('do_some', 2), ('do_more', 2), ('do_heart', 2)]) {
        for (var i = 0; i < times; i++) {
          expect(rung(), tx(lang, name));
          await speak(tester, ear, say(0, 4));
          await wait(tester, 6);
        }
      }
      expect(tester.widget<Text>(find.byKey(const Key('piece'))).data, tx(lang, 'piece_of', {'a': 2, 'b': 3}));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(app.drillPiece, 1);
      expect(find.text(tx(lang, 'd_kept')), findsOneWidget);
      await tester.tap(find.byKey(const Key('go_learn')));
      await tester.pumpAndSettle();
      expect(find.text(tx(lang, 'learn_on')), findsOneWidget);
      await tester.tap(find.byKey(const Key('sheet-go')));
      await wait(tester);
      expect(tester.widget<Text>(find.byKey(const Key('piece'))).data, tx(lang, 'piece_of', {'a': 2, 'b': 3}));
      for (var i = 0; i < 9; i++) {
        await tester.tap(find.byKey(const Key('drill-skip')));
        await tester.pump();
      }
      expect(rung(), tx(lang, 'do_link'));
      await speak(tester, ear, ['|', ...say(4, 15)]);
      await wait(tester, 10);
      expect(find.byKey(const Key('drill-recite')), findsOneWidget);
      expect(app.drillRange, isNull);
      await tester.tap(find.byKey(const Key('drill-recite')));
      await wait(tester);
      expect(find.byType(RecitalScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('$lang: which sura is this', (tester) async {
      final (app, ear) = await open(tester, lang);
      await warm(tester, app);
      await tester.tap(find.byKey(const Key('go_find')));
      await wait(tester);
      final t = RangeText(quran, const Range(18, 10, 10));
      await speak(tester, ear, ['أعوذ', 'بالله', 'من', 'الشيطان', 'الرجيم', '|', ...sayings(t)]);
      await wait(tester);
      expect(tester.widget<Text>(find.byKey(const Key('found-name'))).data, app.rangeText(const Range(18, 10, 10)));
      expect(ear.screenOn, isFalse);
      await tester.tap(find.byKey(const Key('find-open')));
      await tester.pumpAndSettle();
      expect(find.byWidgetPredicate((w) => w is RestVerse && w.ayah == 10 && w.strong), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('find-recite')));
      await wait(tester);
      expect(app.lastRange!.s, 18);
      expect(app.lastRange!.from, 10);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('$lang: the new screens fit a small phone with large text', (tester) async {
      final m = Memory();
      m.take(RangeText(quran, const Range(67, 1, 30)), List.filled(333, Mark.ok), today: 20000);
      final (app, ear) = await open(tester, lang, size: const Size(880, 1760), memory: m, prefs: {'size': 40.0, 'last': '67:1:30'});
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await warm(tester, app);
      await tester.pumpAndSettle();
      for (final (key, go) in const [('go_learn', 'sheet-go'), ('go_quiz', 'quiz-go'), ('go_find', '')]) {
        await tester.ensureVisible(find.byKey(Key(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key(key)));
        await wait(tester);
        expect(tester.takeException(), isNull, reason: key);
        if (go.isNotEmpty) {
          await tester.ensureVisible(find.byKey(Key(go)));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(Key(go)));
          await wait(tester);
        }
        expect(tester.takeException(), isNull, reason: key);
        if (key == 'go_quiz') {
          await tester.tap(find.byKey(const Key('q-unknown')));
          await wait(tester);
          expect(find.byKey(const Key('grade')), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        if (key == 'go_find') {
          await speak(tester, ear, sayings(RangeText(quran, const Range(2, 255, 255)), until: 12));
          expect(find.byKey(const Key('found')), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        await tester.tap(find.byType(BackButton));
        await wait(tester, 5);
        if (key == 'go_quiz') await tester.tap(find.text(tx(lang, 'quit')));
        await tester.pumpAndSettle();
      }
    });
  }

  test('both languages have the same texts', () => expect(texts['ar']!.keys.toSet(), texts['en']!.keys.toSet()));

  test('hopping goes round the whole Quran both ways', () async {
    SharedPreferences.setMockInitialValues({});
    final app = AppState(prefs: await SharedPreferences.getInstance(), quran: quran, memory: Memory(), ear: FakeEar(), vocab: const []);
    expect(app.hop(const Range(1, 1, 7), -1), const Range(114, 1, 6));
    expect(app.hop(const Range(114, 1, 6), 1), const Range(1, 1, 7));
    expect(app.hop(const Range(67, 1, 30), 1), const Range(68, 1, 52), reason: 'whole sura to whole sura');
    expect(app.hop(const Range(1, 1, 7), 1).from, 1);
    expect(app.hop(const Range(1, 1, 7), 1), const Range(2, 1, 286), reason: 'a whole sura leads to a whole sura, however long');
    expect(app.following(const Range(1, 1, 7)).to, lessThan(20), reason: 'but after a recitation a long sura is offered in parts');
    expect(app.onward(RangeText(quran, const Range(67, 1, 30)), [for (var i = 0; i < 333; i++) i < 40 ? Mark.ok : Mark.none]).from, 4);
    expect(app.following(const Range(67, 1, 12)).from, 13);
    expect(app.following(const Range(67, 13, 30)).s, 68);
  });

  test('the next stretch is always a real range', () async {
    SharedPreferences.setMockInitialValues({});
    final app = AppState(prefs: await SharedPreferences.getInstance(), quran: quran, memory: Memory(), ear: FakeEar(), vocab: const []);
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

/// The words of a passage from one of them to the end, as a reciter says them.
List<String> _from(RangeText t, int at) => [for (var i = at; i < t.length; i++) ...[t.passage.forms[i].last, if (i % 5 == 4) '|']];
