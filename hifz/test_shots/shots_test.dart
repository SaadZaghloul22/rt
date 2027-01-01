// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/ear/match.dart';
import 'package:hifz/l10n/strings.dart';
import 'package:hifz/main.dart';
import 'package:hifz/quran/quran.dart';
import 'package:hifz/screens/quiz_screen.dart';
import 'package:hifz/screens/range_sheet.dart';
import 'package:hifz/screens/recital_screen.dart';
import 'package:hifz/screens/settings_screen.dart';
import 'package:hifz/screens/start.dart';
import 'package:hifz/state/app_state.dart';
import 'package:hifz/state/drill.dart' show pieces;
import 'package:hifz/state/memory.dart';
import 'package:hifz/widgets/passage_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/fake_ear.dart';
import '../test/widget_test.dart' show loadFonts, quran, speak, warm;

void main() {
  const size = Size(412, 892), ratio = 2.625;
  final shotKey = GlobalKey();

  Future<void> settle(WidgetTester t, [int ms = 800]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t, 600);
    await t.runAsync(() async {
      final img = await (shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: ratio);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('screenshots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  /// A few weeks of use.
  Memory history(int today) {
    final m = Memory();
    void day(int ago, Range r, [Set<int> slips = const {}]) {
      final t = RangeText(quran, r);
      m.take(t, [for (var i = 0; i < t.length; i++) slips.contains(i) ? Mark.miss : Mark.ok], today: today - ago);
    }

    for (var s = 100; s <= 114; s++) {
      day(20, Range(s, 1, quran.sura(s).count));
    }
    day(6, const Range(67, 1, 12), {40, 77});
    day(5, const Range(18, 1, 10), {31});
    day(4, const Range(36, 1, 21), {52});
    day(3, const Range(67, 1, 12), {77});
    day(2, const Range(2, 255, 257), {33});
    day(1, const Range(67, 13, 20), {21});
    return m;
  }

  testWidgets('screens', (tester) async {
    await loadFonts();
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    final now = DateTime(2026, 12, 30, 9), today = dayOf(now);
    for (final (lang, theme) in [('ar', 1), ('en', 1), ('ar', 2), ('en', 2)]) {
      final p = '$lang${theme == 2 ? '_dark' : ''}_', ear = FakeEar();
      SharedPreferences.setMockInitialValues({'lang': lang, 'theme': theme, 'last': '67:13:20'});
      final app = AppState(prefs: await SharedPreferences.getInstance(), quran: quran, memory: history(today), ear: ear, vocab: ear.vocab, now: () => now);
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: RecallRoot(key: ValueKey(p), app: app, checkUpdates: false)));
      await shot(tester, '${p}1_home');
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first), home = nav.context;

      showRange(tester.element(find.byKey(const Key('lead'))), const Range(18, 1, 10));
      await shot(tester, '${p}2_choose');
      nav.pop();
      await settle(tester);

      // half way through, one word missed
      startRecital(tester.element(find.byKey(const Key('lead'))), const Range(67, 1, 5));
      await settle(tester);
      final t = RangeText(quran, const Range(67, 1, 5));
      await speak(tester, ear, sayings(t, until: 27));
      ear.send(Float32List(4000)..fillRange(0, 4000, .07));
      await shot(tester, '${p}3_listening');
      await tester.tap(find.byKey(const Key('hint')));
      await shot(tester, '${p}3b_hint');
      await speak(tester, ear, _rest(t, 27, {36, 37}, {}, 44));
      await shot(tester, '${p}3f_slip');
      await speak(tester, ear, _rest(t, 44, {}, {45}));
      await tester.tap(find.byKey(const Key('finish')));
      await shot(tester, '${p}4_result');
      await tester.ensureVisible(find.byKey(const ValueKey('w36')));
      await tester.tap(find.byKey(const ValueKey('w36')));
      await shot(tester, '${p}5_word');
      nav.pop();
      await settle(tester);
      nav.pop();
      await settle(tester);
      expect(find.byType(RecitalScreen), findsNothing);

      // the whole sura on the screen, in the middle of a passage
      startRecital(tester.element(find.byKey(const Key('lead'))), const Range(67, 13, 18));
      await settle(tester);
      final t2 = RangeText(quran, const Range(67, 13, 18));
      await speak(tester, ear, sayings(t2, until: 14));
      await tester.tap(find.byKey(const Key('look')));
      await shot(tester, '${p}3c_sura');
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 260));
      await shot(tester, '${p}3d_before');
      await speak(tester, ear, [for (var i = 14; i < t2.length; i++) ...[t2.passage.forms[i].last, if (i % 5 == 4) '|']]);
      await tester.tap(find.byKey(const Key('next_sura')));
      await shot(tester, '${p}3e_moved');
      nav.pop();
      await settle(tester);

      // learning new verses
      await warm(tester, app);
      showRange(tester.element(find.byKey(const Key('lead'))), const Range(18, 10, 12), learn: true);
      await shot(tester, '${p}10_learn');
      await tester.tap(find.byKey(const Key('sheet-go')));
      await settle(tester);
      final t3 = RangeText(quran, const Range(18, 10, 12)), end = pieces(t3).first.to;
      for (var i = 0; i < 4; i++) {
        await speak(tester, ear, [for (var k = 0; k < end; k++) t3.passage.forms[k].last, '|', '|']);
        await settle(tester, 600);
      }
      await speak(tester, ear, [for (var k = 0; k < 7; k++) t3.passage.forms[k].last]);
      await shot(tester, '${p}11_drill');
      nav.pop();
      await settle(tester, 6000);

      // the test
      showQuiz(tester.element(find.byKey(const Key('lead'))));
      await shot(tester, '${p}12_quiz');
      nav.pop();
      await settle(tester);
      startQuiz(tester.element(find.byKey(const Key('lead'))), const [Range(67, 2, 4), Range(67, 15, 17)], 2);
      await settle(tester);
      for (var i = 0; i < 2; i++) {
        final v = tester.widget<PassageView>(find.byType(PassageView)), given = [for (var k = 0; k < v.text.length; k++) if (!v.cover!(k)) k].length, a = v.text;
        await speak(tester, ear, [for (var k = given; k < given + 5; k++) a.passage.forms[k].last]);
        await shot(tester, '$p${i == 0 ? '13_ask' : '13b_ask'}');
        await speak(tester, ear, [for (var k = given + 5; k < a.length; k++) if (i == 0 || k != a.length - 4) a.passage.forms[k].last, '|', '|']);
        await settle(tester, 1500);
        await shot(tester, '$p${i == 0 ? '14_right' : '14b_slip'}');
        await tester.tap(find.byKey(const Key('q-next')));
        await settle(tester);
      }
      await shot(tester, '${p}15_score');
      nav.pop();
      await settle(tester);

      // which sura
      startFind(tester.element(find.byKey(const Key('lead'))));
      await settle(tester);
      await speak(tester, ear, ['ان', 'الله', 'علي', 'كل', 'شيء']);
      await shot(tester, '${p}16_maybe');
      nav.pop();
      await settle(tester);
      startFind(tester.element(find.byKey(const Key('lead'))));
      await settle(tester);
      await speak(tester, ear, sayings(RangeText(quran, const Range(18, 10, 10))));
      await shot(tester, '${p}17_found');
      await tester.tap(find.byKey(const Key('find-open')));
      await shot(tester, '${p}18_reader');
      nav.pop();
      await settle(tester);
      nav.pop();
      await settle(tester);

      await tester.tap(find.byIcon(Icons.event_repeat_outlined));
      await shot(tester, '${p}6_review');
      await tester.tap(find.byIcon(Icons.edit_note_outlined));
      await shot(tester, '${p}7_slips');
      app.delay = .6;
      nav.push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
      await settle(tester);
      await shot(tester, '${p}8_settings');
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await shot(tester, '${p}8b_settings');
      nav.pop();
      await settle(tester);
      nav.push(MaterialPageRoute<bool>(builder: (_) => const PrepareScreen()));
      await shot(tester, '${p}9_prepare');
      expect(home.mounted, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
    expect(appLangs.length, 2);
  }, timeout: const Timeout(Duration(minutes: 12)));
}

List<String> _rest(RangeText t, int from, Set<int> skip, Set<int> change, [int? to]) => [
      for (var i = from; i < (to ?? t.length); i++)
        if (!skip.contains(i)) ...[change.contains(i) ? 'محمد' : t.passage.forms[i].last, if (i % 5 == 4) '|'],
    ];
