import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zakhrafa/core/styles.dart';
import 'package:zakhrafa/main.dart';
import 'package:zakhrafa/process_text.dart';
import 'package:zakhrafa/state/app_state.dart';

void main() {
  group('arabic styles', () {
    test('tatweel only between joining letters', () {
      expect(Zk.stretch('محمد', 'ـ'), 'مـحـمـد');
      // ر and د do not join the next letter
      expect(Zk.stretch('رد', 'ـ'), 'رد');
      expect(Zk.stretch('سارة', 'ـ'), 'سـارة');
    });
    test('marks follow every Arabic letter', () {
      expect(Zk.marks('نور', 'ّ'), 'نّوّرّ');
    });
    test('generate gives many unique results without the input itself', () {
      final r = Zk.generate('محمد');
      expect(r.length, greaterThan(30));
      expect(r.toSet().length, r.length);
      expect(r, isNot(contains('محمد')));
      expect(r.any((s) => s.contains('꧁')), isTrue);
      expect(Zk.generate('   '), isEmpty);
    });
  });

  group('latin styles', () {
    String style(String id, String t) => Zk.latin(t, Zk.latinStyles.firstWhere((s) => s.$1 == id).$2);

    test('unicode alphabets', () {
      expect(style('bold', 'Ab1'), '𝐀𝐛𝟏');
      expect(style('italic', 'h'), 'ℎ');
      expect(style('script', 'Be'), 'ℬℯ');
      expect(style('double', 'R2'), 'ℝ𝟚');
      expect(style('fraktur', 'C'), 'ℭ');
      expect(style('circled', 'a1'), 'ⓐ①');
      expect(style('wide', 'Hi'), 'Ｈｉ');
      expect(style('small_caps', 'abc'), 'ᴀʙᴄ');
    });
    test('English fonts added in 1.1', () {
      expect(style('currency', 'Ab'), '₳฿');
      expect(style('asian', 'abc'), '卂乃匚');
      expect(style('magic', 'a'), 'ꍏ');
      expect(style('regional', 'ab c'), '🇦\u200B🇧 🇨');
      expect(style('hearts_between', 'Sara'), 'S♥a♥r♥a');
      expect(style('spaced', 'Hi you'), 'H i   y o u');
      expect(style('vapor', 'ok'), 'Ｏ Ｋ');
      expect(style('parenthesized', 'A1'), '⒜⑴');
      expect(Zk.latinStyles.length, greaterThanOrEqualTo(42));
    });
    test('text art wraps Latin names in a font and Arabic names as typed', () {
      final en = Zk.generate('Sara');
      expect(en.length, greaterThan(90));
      expect(en.toSet().length, en.length);
      expect(en, contains('░▒▓█ 𝗦𝗮𝗿𝗮 █▓▒░'));
      final ar = Zk.generate('نورة');
      expect(ar, contains('░▒▓█ نورة █▓▒░'));
    });
    test('random nicknames are short, Latin and varied', () {
      final r = Random(7);
      final names = {for (var i = 0; i < 60; i++) Zk.randomNick(r)};
      expect(names.length, greaterThan(40));
      for (final n in names) {
        expect(n.length, inInclusiveRange(4, 18), reason: n);
        expect(RegExp(r'^[A-Za-z0-9_.]+$').hasMatch(n), isTrue, reason: n);
      }
    });
    test('upside down reverses', () {
      expect(style('upside', 'ab'), 'qɐ');
    });
    test('mixed text keeps Arabic as typed', () {
      expect(style('bold', 'سارة Sara'), 'سارة 𝐒𝐚𝐫𝐚');
    });
    test('every style maps every letter (no gaps)', () {
      for (final (id, f) in Zk.latinStyles) {
        final out = Zk.latin('AZaz', f);
        expect(out, isNot(equals('AZaz')), reason: id);
      }
    });
    test('visible length ignores combining marks', () {
      expect(Zk.visibleLength(style('strike', 'abc')), 3);
      expect(Zk.visibleLength('مـحـمـد'), 7);
    });
  });

  group('state', () {
    test('favourites, recent and copies persist', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final a = AppState(prefs);
      a.toggleFavorite('꧁ محمد ꧂');
      a.addRecent('محمد');
      a.countCopy();
      final b = AppState(prefs);
      expect(b.favorites, ['꧁ محمد ꧂']);
      expect(b.recent, ['محمد']);
      expect(b.copies, 1);
    });
  });

  group('app', () {
    Future<AppState> pump(WidgetTester tester, {String lang = 'ar'}) async {
      SharedPreferences.setMockInitialValues({'lang': lang});
      final app = AppState(await SharedPreferences.getInstance());
      await tester.binding.setSurfaceSize(const Size(420, 900));
      await tester.pumpWidget(ZkRoot(app: app, checkUpdates: false));
      await tester.pumpAndSettle();
      return app;
    }

    testWidgets('typing shows styles; tap copies', (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
        return null;
      });
      final app = await pump(tester);
      await tester.enterText(find.byKey(const Key('input')), 'محمد');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('مـحـمـد'), findsOneWidget);
      await tester.tap(find.text('مـحـمـد'));
      await tester.pump();
      expect(copied, ['مـحـمـد']);
      expect(app.copies, 1);
      await tester.pump(const Duration(seconds: 3));
      expect(app.recent, ['محمد']);
    });

    testWidgets('sample chip, save and saved tab', (tester) async {
      final app = await pump(tester);
      await tester.ensureVisible(find.text('Sara').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sara').first);
      await tester.pumpAndSettle();
      expect(find.text('𝐒𝐚𝐫𝐚'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.star_border_rounded).first);
      await tester.pumpAndSettle();
      expect(app.favorites.length, 1);
      await tester.tap(find.text('المحفوظة').last);
      await tester.pumpAndSettle();
      expect(find.text(app.favorites.first), findsOneWidget);
    });

    testWidgets('long-press a symbol adds it to the name', (tester) async {
      await pump(tester);
      await tester.enterText(find.byKey(const Key('input')), 'لمى');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('رموز').last);
      await tester.pumpAndSettle();
      await tester.longPress(find.text('♡').first);
      await tester.pumpAndSettle();
      expect(find.text('لمى♡'), findsOneWidget);
    });

    testWidgets('gamer names, clan tag and invisible name', (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
        return null;
      });
      await pump(tester);
      await tester.tap(find.text('ألعاب').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('game-input')), 'Ali');
      await tester.enterText(find.byKey(const Key('tag-input')), 'KSA');
      await tester.pump();
      await tester.tap(find.byKey(const Key('invisible-copy')));
      await tester.pump();
      final games = find.descendant(of: find.byKey(const Key('games-list')), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.text('『KSA』Ali'), 200, scrollable: games);
      expect(find.text('『KSA』Ali'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('꧁Ali꧂'), 200, scrollable: games);
      expect(find.text('꧁Ali꧂'), findsOneWidget);
      await tester.pump();
      expect(copied.first, '\u3164');
    });

    test('game names cover Arabic and Latin', () {
      expect(Zk.gameNames(''), isEmpty);
      final ar = Zk.gameNames('سلطان');
      expect(ar.length, greaterThanOrEqualTo(Zk.gameTemplates.length));
      expect(ar.toSet().length, ar.length);
      expect(Zk.gameNames('Ali', tag: 'X').first, '『X』Ali');
    });

    testWidgets('english interface', (tester) async {
      await pump(tester, lang: 'en');
      expect(find.text('Fancy Text & Name Styles'), findsOneWidget);
      expect(find.text('Symbols'), findsOneWidget);
      expect(find.widgetWithText(ActionChip, 'Shadow'), findsOneWidget);
      await tester.tap(find.text('Games').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('random-name')));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byKey(const Key('game-input')));
      expect(field.controller!.text, isNotEmpty);
      expect(find.textContaining(field.controller!.text), findsWidgets);
    });
  });

  group('style text in any app', () {
    late List<MethodCall> calls;
    setUp(() {
      calls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(processTextChannel, (c) async {
        calls.add(c);
        return null;
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(processTextChannel, null));

    Future<void> pumpSheet(WidgetTester tester, {String text = 'محمد', bool readOnly = false, String lang = 'ar'}) async {
      await tester.binding.setSurfaceSize(const Size(420, 900));
      await tester.pumpWidget(ProcessTextApp(text: text, readOnly: readOnly, lang: lang));
      await tester.pumpAndSettle();
    }

    testWidgets('tapping a style returns it to the calling app', (tester) async {
      await pumpSheet(tester);
      expect(find.text('اختر الزخرفة'), findsOneWidget);
      final first = Zk.generate('محمد').first;
      expect(find.text(first), findsOneWidget);
      await tester.tap(find.byKey(const Key('pt-item-0')));
      await tester.pump();
      expect(calls.single.method, 'finish');
      expect((calls.single.arguments as Map)['text'], first);
      // A second tap must not send a second result.
      await tester.tap(find.byKey(const Key('pt-item-1')));
      await tester.pump();
      expect(calls.length, 1);
    });

    testWidgets('editing regenerates; close returns nothing', (tester) async {
      await pumpSheet(tester, text: 'Ali', lang: 'en');
      expect(find.text('Pick a style'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('pt-input')), 'Sara');
      await tester.pump();
      expect(find.text(Zk.generate('Sara').first), findsOneWidget);
      await tester.tap(find.byKey(const Key('pt-close')));
      await tester.pump();
      expect(calls.single.method, 'finish');
      expect((calls.single.arguments as Map)['text'], isNull);
    });

    testWidgets('read-only text is copied, then the sheet closes', (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
        return null;
      });
      await pumpSheet(tester, readOnly: true);
      expect(find.text('هذا النص لا يمكن تعديله هنا، فاضغط على الزخرفة لنسخها.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('pt-item-0')));
      await tester.pump();
      expect(copied, [Zk.generate('محمد').first]);
      await tester.pump(const Duration(seconds: 1));
      expect(calls.single.method, 'finish');
      expect((calls.single.arguments as Map)['text'], isNull);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });

    testWidgets('home shows the tip once until dismissed', (tester) async {
      SharedPreferences.setMockInitialValues({'lang': 'ar'});
      final app = AppState(await SharedPreferences.getInstance());
      await tester.binding.setSurfaceSize(const Size(420, 900));
      await tester.pumpWidget(ZkRoot(app: app, checkUpdates: false));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tip-anywhere')), findsOneWidget);
      await tester.tap(find.byKey(const Key('tip-anywhere-ok')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tip-anywhere')), findsNothing);
      expect(app.prefs.getBool('tip_anywhere'), isFalse);
      expect(AppState(app.prefs).tipAnywhere, isFalse);
    });
  });
}
