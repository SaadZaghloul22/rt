import 'dart:io';
import 'dart:math';

import 'package:citizen/data/bank.dart';
import 'package:citizen/data/glossary.dart';
import 'package:citizen/data/study.dart';
import 'package:citizen/main.dart';
import 'package:citizen/screens/common.dart';
import 'package:citizen/services/voice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test_shots/shot_kit.dart';

Bank load() => parseBank(File('assets/data/de.json').readAsStringSync(), File('assets/data/us.json').readAsStringSync());

Future<Study> study([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues(saved);
  return Study(await SharedPreferences.getInstance(), load(), now: () => DateTime(2026, 12, 22, 12));
}

void main() {
  setUpAll(loadFonts);
  final arabic = RegExp('[\u0621-\u064A]'), latin = RegExp('[A-Za-z]');

  test('the German questions are complete', () {
    final b = load();
    expect(b.stand, '07.05.2025');
    expect(b.general.length, 289);
    expect(b.states.length, 16);
    expect(b.questions.map((q) => q.id).toSet().length, b.questions.length);
    for (final s in b.states.keys) {
      expect(b.ofTopic(s).length, 8, reason: s);
      expect(arabic.hasMatch(b.states[s]!.$2), isTrue);
    }
    for (final t in germanTopics) {
      expect(b.ofTopic(t).length, greaterThan(15), reason: t);
      expect(topicNames[t], isNotNull);
      expect(stampNames[t], isNotNull);
    }
    expect(b.general.every((q) => germanTopics.contains(q.topic)), isTrue);
    for (final q in b.questions) {
      expect((q.answers.length, q.arabicAnswers.length), (4, 4), reason: q.id);
      expect(q.answers.toSet().length, 4, reason: q.id);
      expect(q.arabicAnswers.toSet().length, 4, reason: q.id);
      expect(q.right, inInclusiveRange(0, 3));
      expect(latin.hasMatch(q.text) && arabic.hasMatch(q.arabic), isTrue, reason: q.id);
      for (final s in [q.text, q.arabic, q.why, ...q.answers, ...q.arabicAnswers]) {
        expect(s, s.trim());
        expect(s.contains('  ') || s.contains('|'), isFalse, reason: '${q.id} $s');
      }
      // Years and numbers are the same in both languages.
      final digits = RegExp(r'\d{4}');
      for (var i = 0; i < 4; i++) {
        expect(digits.allMatches(q.arabicAnswers[i]).map((m) => m[0]).toList(), digits.allMatches(q.answers[i]).map((m) => m[0]).toList(), reason: '${q.id} $i');
      }
    }
  });

  test('answers that everybody knows', () {
    final b = load();
    String right(String id) {
      final q = b.questions.firstWhere((q) => q.id == id);
      return '${q.answers[q.right]} = ${q.arabicAnswers[q.right]}';
    }

    expect(right('6'), 'Grundgesetz = القانون الأساسي (Grundgesetz)');
    expect(right('24'), '16 = 16');
    expect(right('72'), 'Friedrich Merz = فريدريش ميرتس');
    expect(right('75'), 'Frank-Walter Steinmeier = فرانك فالتر شتاينماير');
    expect(right('107'), '4 Jahre = 4 سنوات');
    expect(right('117'), '5% = 5%');
    expect(right('153'), startsWith('Ende des Zweiten Weltkriegs in Europa'));
    expect(right('188'), '1961 = 1961');
    expect(right('214'), 'schwarz-rot-gold = أسود، أحمر، ذهبي');
    expect(right('236'), '27 = 27');
    expect(right('BY-7'), 'München. = ميونخ');
    expect(right('BE-9'), startsWith('Regierende Bürgermeisterin/Regierender Bürgermeister'));
    expect(right('HB-3'), '4 = 4 سنوات');
    expect(right('NW-5'), 'grün-weiß-rot = أخضر، أبيض، أحمر');
  });

  test('the US questions are complete', () {
    final b = load();
    expect(b.civics.map((c) => c.number), [for (var i = 1; i <= 128; i++) i]);
    expect(b.civics.where((c) => c.senior).length, 20);
    expect(b.civics.where((c) => c.changing == 'own').map((c) => c.number), [23, 29, 61, 62]);
    expect(b.civics.where((c) => c.changing == 'now').map((c) => c.number), [30, 38, 39, 57]);
    for (final c in b.civics) {
      expect(c.answers.length, c.arabicAnswers.length, reason: '${c.number}');
      expect(c.answers.every((a) => a.trim().isNotEmpty) && c.arabicAnswers.every((a) => a.trim().isNotEmpty), isTrue, reason: '${c.number}');
      expect(c.easy.every((i) => i >= 0 && i < c.answers.length), isTrue);
      expect(arabic.hasMatch(c.arabic), isTrue);
      expect(usGroups.contains(c.group), isTrue);
      // "Name two ..." needs two answers to learn.
      final asks = RegExp(r'^(?:Name (two|three)|What are (two|three)|There were 13 original states\. Name (five))').firstMatch(c.text);
      if (asks != null && !const [19].contains(c.number)) {
        final n = const {'two': 2, 'three': 3, 'five': 5}[asks[1] ?? asks[2] ?? asks[3]];
        // One accepted answer may already name them all.
        expect(c.easy.length == n || c.number == 16, isTrue, reason: c.text);
      }
    }
    expect(capitals.length, 50);
    expect(b.civics[78].answers.first, 'July 4, 1776');
  });

  test('every word to learn occurs in the questions', () {
    final b = load(), seen = <String>{};
    for (final q in b.questions) {
      for (final text in [q.text, ...q.answers]) {
        for (final m in RegExp('[A-Za-zÄÖÜäöüß]+').allMatches(text)) {
          if (lookUp(m[0]!) case final w?) seen.add(w.german);
        }
      }
    }
    expect(glossary.length, greaterThan(160));
    expect(glossary.map((w) => w.german).toSet().difference(seen), isEmpty);
    expect(lookUp('Grundgesetzes')!.arabic, 'الدستور الألماني');
    expect(lookUp('Bundesländern')!.german, 'das Bundesland');
    expect(lookUp('Bürgerinnen')!.german, 'der Bürger');
    expect(lookUp('Regierungschef'), isNull);
    expect(lookUp('Deutschland'), isNull);
  });

  test('boxes, mistakes, stamps and exams', () async {
    final s = await study({'box': '{"1":1,"2":3,"zz":9}', 'land': 'XX', 'runs': <String>['de|20|33|1.1.2026', 'broken'], 'stamps': 'not json'});
    expect((s.box('1'), s.box('2'), s.box('zz'), s.land), (1, 3, 0, null));
    expect(s.runs.length, 1);
    expect(s.lastRun(true)!.right, 20);
    expect(s.lastRun(false), isNull);
    expect(s.germanMistakes.map((q) => q.id), ['1']);
    expect(s.germanQueue('de').first.id, '1');
    expect(s.germanQueue('de').last.id, '2');
    s.answered('1', true);
    expect(s.germanMistakes, isEmpty);
    expect(s.progress('land'), (0, 0));
    expect(s.exam(Random(1)).length, 33);
    s.choose(land: 'BE');
    for (var i = 0; i < 20; i++) {
      final e = s.exam(Random(i));
      expect(e.length, 33);
      expect(e.toSet().length, 33);
      expect(e.where((q) => q.topic == 'BE').length, 3);
    }
    for (final q in s.germanPool('land')) {
      expect(s.stamps['land'], isNull);
      s.answered(q.id, true);
    }
    expect(s.stamps['land'], '22.12.2026');
    s.choose(land: 'HH');
    expect(s.stamps['land'], isNull);
    expect(s.interview(Random(3)).length, 20);
    expect((s.interviewPass, s.interviewFail), (12, 9));
    s.choose(senior: true);
    expect(s.interview(Random(3)).every((c) => c.senior), isTrue);
    expect((s.interviewSize, s.interviewPass, s.interviewFail), (10, 6, 5));
    final capital = s.bank.civics[61], governor = s.bank.civics[60];
    expect(s.own(capital), '');
    s.choose(usState: 'Texas');
    expect(s.own(capital), 'Austin');
    s.setOwn(governor, ' Somebody ');
    // Everything is there after a restart.
    final again = Study(await SharedPreferences.getInstance(), s.bank);
    expect((again.land, again.senior, again.usState, again.own(governor)), ('HH', true, 'Texas', 'Somebody'));
    expect(again.box('1'), 2);
  });

  for (final (label, size) in [('phone', const Size(412, 915)), ('small phone', const Size(320, 568))]) {
    Future<(Study, SilentVoice)> start(WidgetTester t, [Map<String, Object> saved = const {}]) async {
      final s = await study(saved), v = SilentVoice();
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      t.view.padding = const FakeViewPadding(top: 48, bottom: 32);
      addTearDown(t.view.reset);
      await t.pumpWidget(CitizenApp(study: s, voice: v, checkUpdates: false));
      await settle(t);
      return (s, v);
    }

    testWidgets('Germany on a $label: practise, words, mistakes', (t) async {
      final (s, v) = await start(t);
      await tapOn(t, 'start');
      await settle(t);
      for (var i = 0; i < 20; i++) {
        final q = s.bank.general[i];
        expect(find.text(q.arabic), findsOneWidget, reason: q.id);
        await t.tap(find.byKey(const Key('listen')));
        final pick = i < 3 ? (q.right + 1) % 4 : q.right;
        await t.scrollUntilVisible(find.byKey(Key('answer-$pick')), 60, scrollable: find.byType(Scrollable).last);
        await settle(t, 300);
        await t.tap(find.byKey(Key('answer-$pick')));
        await settle(t, 300);
        await t.tap(find.byKey(const Key('next')));
        await settle(t, 300);
      }
      expect(v.said.length, 20);
      expect(find.text('17 / 20'), findsOneWidget);
      await tapOn(t, 'finish');
      await settle(t);
      expect(s.germanMistakes.length, 3);
      await tapOn(t, 'mistakes');
      await settle(t);
      // The Arabic can be switched off; the answer then brings it back.
      await t.tap(find.byKey(const Key('arabic')));
      await settle(t, 400);
      expect(find.text(s.bank.general.first.arabic), findsNothing);
      await goBack(t);
      await settle(t);
      for (final topic in germanTopics) {
        await tapOn(t, 'topic-$topic');
        await settle(t);
        expect(find.byKey(const Key('answer-0')), findsOneWidget, reason: topic);
        await goBack(t);
        await settle(t);
      }
      await tapOn(t, 'words');
      await settle(t);
      await t.enterText(find.byKey(const Key('find')), 'الدستور');
      await settle(t, 300);
      await t.tap(find.byKey(const Key('word-0')));
      await settle(t, 300);
      await t.enterText(find.byKey(const Key('find')), 'qqq');
      await settle(t, 300);
      expect(find.byKey(const Key('word-0')), findsNothing);
      await goBack(t);
      await settle(t);
      await tapOn(t, 'sources');
      await settle(t);
      expect(find.textContaining('لا يمثل أي جهة حكومية'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await settle(t, 300);
    });

    testWidgets('Germany on a $label: the mock exam', (t) async {
      final (s, _) = await start(t);
      await tapOn(t, 'exam');
      await settle(t);
      // The state has to be known first.
      await t.scrollUntilVisible(find.byKey(const Key('land-TH')), 120, scrollable: find.byType(Scrollable).last);
      await settle(t, 400);
      await t.tap(find.byKey(const Key('land-TH')));
      await settle(t);
      expect(s.land, 'TH');
      for (var i = 0; i < 33; i++) {
        final text = t.widgetList<Text>(find.byType(Text)).map((w) => w.data).toList();
        expect(text.any((x) => x != null && x.startsWith('سؤال ${i + 1} من 33')), isTrue, reason: '$i');
        final card = find.byKey(const Key('answer-0'));
        await t.ensureVisible(card);
        await settle(t, 100);
        await t.tap(card);
        await settle(t, 200);
        if (i < 32) {
          await t.tap(find.byKey(const Key('next')));
          await settle(t, 200);
        }
      }
      await t.tap(find.byKey(const Key('to-31')));
      await settle(t, 200);
      await t.tap(find.byKey(const Key('next')));
      await settle(t, 200);
      await t.tap(find.byKey(const Key('submit')));
      await settle(t);
      expect(s.runs.first.asked, 33);
      expect(find.text('${s.runs.first.right} / 33'), findsOneWidget);
      await tapOn(t, 'repeat');
      await settle(t);
      expect(find.text('أخطاء الامتحان'), findsOneWidget);
      await goBack(t);
      await settle(t);
      // Leaving half way asks first; handing in an empty exam too.
      await tapOn(t, 'exam');
      await settle(t);
      await t.tap(find.byType(BackButton));
      await settle(t);
      await t.tap(find.byKey(const Key('sure')));
      await settle(t);
      expect(find.byKey(const Key('exam')), findsOneWidget);
      expect(s.runs.length, 1);
      await t.pumpWidget(const SizedBox());
      await settle(t, 300);
    });

    testWidgets('America on a $label: cards, own answers, interview', (t) async {
      final (s, v) = await start(t, {'german': false});
      await tapOn(t, 'start');
      await settle(t);
      for (var i = 0; i < 20; i++) {
        expect(find.text(s.bank.civics[i].text), findsOneWidget);
        await t.tap(find.byKey(const Key('show')));
        await settle(t, 300);
        await t.tap(find.byKey(Key(i == 4 ? 'no' : 'yes')));
        await settle(t, 300);
      }
      expect(find.text('19 / 20'), findsOneWidget);
      await tapOn(t, 'finish');
      await settle(t);
      expect(s.usMistakes.map((c) => c.number), [5]);
      for (final g in usGroups) {
        await tapOn(t, 'topic-$g');
        await settle(t);
        await t.tap(find.byKey(const Key('listen')));
        await goBack(t);
        await settle(t);
      }
      expect(v.said.length, 3);
      await tapOn(t, 'exam');
      await settle(t);
      for (var i = 0; i < 12; i++) {
        await t.tap(find.byKey(const Key('show')));
        await settle(t, 300);
        await t.tap(find.byKey(const Key('yes')));
        await settle(t, 300);
      }
      expect(find.text('12 / 12'), findsOneWidget);
      expect(find.text('نجحت'), findsOneWidget);
      await tapOn(t, 'finish');
      await settle(t);
      await tapOn(t, 'senior');
      await settle(t);
      expect(s.senior, isTrue);
      await tapOn(t, 'exam');
      await settle(t);
      for (var i = 0; i < 5; i++) {
        await t.tap(find.byKey(const Key('show')));
        await settle(t, 300);
        await t.tap(find.byKey(const Key('no')));
        await settle(t, 300);
      }
      expect(find.text('ليس بعد'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await settle(t, 300);
    });
  }

  testWidgets('tapping a German word shows its meaning', (t) async {
    final s = await study({'land': 'BE'});
    t.view.physicalSize = const Size(640, 1136);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(CitizenApp(study: s, voice: SilentVoice(works: false), checkUpdates: false));
    await settle(t);
    await tapOn(t, 'start');
    await settle(t);
    await t.tap(find.byKey(const Key('listen')));
    await settle(t);
    expect(find.textContaining('غير مثبت على هاتفك'), findsOneWidget);
    expect(find.byKey(const Key('word')), findsNothing);
    await t.tapOnText(find.textRange.ofSubstring('Regierung'));
    await settle(t, 300);
    expect(find.descendant(of: find.byKey(const Key('word')), matching: find.textContaining('=  الحكومة', findRichText: true)), findsWidgets);
    await t.pumpWidget(const SizedBox());
    await settle(t, 300);
  });

  testWidgets('stamps fit their frame', (t) async {
    await t.pumpWidget(const MaterialApp(home: Center(child: Stamp('الانتخابات', day: '22.12.2026', size: 70))));
    expect(t.takeException(), isNull);
  });
}
