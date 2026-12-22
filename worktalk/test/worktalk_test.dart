import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:worktalk/data/phrases.dart';
import 'package:worktalk/data/respell.dart';
import 'package:worktalk/data/words.dart';
import 'package:worktalk/kit/kit.dart';
import 'package:worktalk/main.dart';
import 'package:worktalk/screens/common.dart';
import 'package:worktalk/services/voice.dart';

import '../test_shots/shot_kit.dart';

List<Topic> load() => parseTopics(File('assets/data/phrases.txt').readAsStringSync());

void main() {
  setUpAll(loadFonts);
  setUp(() => Lang.picked.value = null);

  test('every text exists in every language', () {
    expect(words.keys.toSet(), spoken.toSet());
    for (final l in spoken) {
      expect(words[l]!.keys.toSet(), words['en']!.keys.toSet(), reason: l);
      expect(words[l]!.values.every((v) => v.trim().isNotEmpty), isTrue, reason: l);
      for (final t in load()) {
        expect(words[l]!['c_${t.id}'], isNotNull, reason: '$l ${t.id}');
      }
    }
  });

  test('every phrase is complete, in the right script, for men and women', () {
    final topics = load();
    expect(topics.length, 14);
    final all = [for (final t in topics) ...t.phrases];
    expect(all.length, greaterThan(150));
    expect(all.map((p) => p.id).toSet().length, all.length);
    final right = {'ar': RegExp('[\u0621-\u064A]'), 'ur': RegExp('[\u0600-\u06FF]'), 'bn': RegExp('[\u0980-\u09FF]'), 'hi': RegExp('[\u0900-\u097F]'), 'id': RegExp('[A-Za-z]'), 'fil': RegExp('[A-Za-z]'), 'en': RegExp('[A-Za-z]')};
    final wrong = {'ar': RegExp('[A-Za-zٹڈڑںےہگچپکی\u0900-\u09FF]'), 'ur': RegExp('[A-Za-z\u0900-\u09FF]'), 'bn': RegExp('[A-Za-z\u0600-\u06FF\u0900-\u0963]'), 'hi': RegExp('[A-Za-z\u0600-\u06FF\u0980-\u09FF]'), 'id': RegExp('[\u0600-\u09FF]'), 'fil': RegExp('[\u0600-\u09FF]'), 'en': RegExp('[\u0600-\u09FF]')};
    for (final p in all) {
      expect(p.picture.isNotEmpty, isTrue);
      for (final l in spoken) {
        for (final me in [false, true]) {
          for (final them in [false, true]) {
            final s = p.say(l, speakerWoman: me, listenerWoman: them);
            expect(right[l]!.hasMatch(s), isTrue, reason: '${p.id} $l $s');
            expect(wrong[l]!.hasMatch(s), isFalse, reason: '${p.id} $l $s');
            expect(RegExp(r'[{}\[\]|]').hasMatch(s) || s != s.trim() || s.contains('  '), isFalse, reason: '${p.id} $l "$s"');
          }
        }
      }
      expect(RegExp(r"^[A-Za-z' ,!?-]+$").hasMatch(p.latin(speakerWoman: true, listenerWoman: true)), isTrue, reason: p.latin());
    }
    final room = all.firstWhere((p) => p.id == 'room');
    expect(room.say('ar'), 'نظّف الغرفة من فضلك');
    expect(room.say('ar', listenerWoman: true), 'نظّفي الغرفة من فضلك');
    final sick = all.firstWhere((p) => p.id == 'sick');
    expect(sick.say('ar', speakerWoman: true), 'أنا مريضة');
    expect(sick.latin(speakerWoman: true), 'ana mareeda');
    expect(all.firstWhere((p) => p.id == 'askmed').say('ar', listenerWoman: true), startsWith('اسألينا'));
  });

  test('reading help uses the letters of the reader', () {
    expect(fromLatin('haleeb', 'hi'), 'हलीब');
    expect(fromLatin('haleeb', 'bn'), 'হালীব');
    expect(fromLatin("shukran", 'hi'), 'शुक्रन');
    expect(fromLatin('khubz', 'hi'), 'ख़ुब्ज़');
    for (final t in load()) {
      for (final p in t.phrases) {
        for (final l in ['hi', 'bn']) {
          final s = fromLatin(p.latin(), l);
          expect(RegExp('[a-z]').hasMatch(s), isFalse, reason: '$l ${p.latin()} $s');
        }
        for (final l in ['hi', 'bn', 'id', 'fil']) {
          final s = toArabic(p.say(l), l)!;
          expect(RegExp('[A-Za-z\u0900-\u09FF]').hasMatch(s), isFalse, reason: '$l ${p.say(l)} -> $s');
        }
      }
    }
    expect(toArabic('bread', 'en'), isNull);
  });

  test('two sides, swapping, search and today', () async {
    SharedPreferences.setMockInitialValues({'today': <String>['+room', 'gone', 'dishes'], 'saved': <String>['nothing', 'sick'], 'theirs': 'xx'});
    final prefs = await SharedPreferences.getInstance();
    final talk = Talk(prefs, load(), fallback: 'ar');
    expect((talk.mine, talk.theirs), ('ar', 'bn'));
    expect(talk.today, {'room': true, 'dishes': false});
    expect(talk.saved, ['sick']);
    talk.choose(mine: 'bn');
    expect((talk.mine, talk.theirs), ('bn', 'ar'));
    talk.choose(theirs: 'bn');
    expect((talk.mine, talk.theirs), ('ar', 'bn'));
    talk.choose(theirs: 'hi', themWoman: true);
    expect(talk.my(talk['room']), 'نظّفي الغرفة من فضلك');
    talk.swap();
    expect((talk.mine, talk.theirs, talk.meWoman, talk.themWoman), ('hi', 'ar', true, false));
    expect(talk.their(talk['sick']), 'أنا مريضة');
    // The answer comes from the other side.
    expect(talk.theirAnswer(talk['yes']), 'نعم');
    talk.swap();
    expect(talk.find('مطبخ').map((p) => p.id), contains('kitchen_clean'));
    expect(talk.find('الغرفه').map((p) => p.id), contains('room'));
    expect(talk.find('कमरा').map((p) => p.id), contains('room'));
    expect(talk.find('   '), isEmpty);
    expect(talk.message, contains('कमरा साफ़ कर दीजिए\nنظّفي الغرفة من فضلك'));
    talk.tick('dishes', true);
    expect(Talk(prefs, load()).today, {'room': true, 'dishes': true});
    talk.clearToday();
    expect(Talk(prefs, load()).today, isEmpty);
  });

  for (final lang in spoken) {
    for (final (label, size) in [('phone', const Size(412, 915)), ('small phone', const Size(320, 568))]) {
      testWidgets('$lang on a $label: set up, talk, answer, list', (t) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final talk = Talk(prefs, load(), fallback: lang);
        Lang.picked.value = lang;
        final voice = SilentVoice();
        t.view.physicalSize = size * 2;
        t.view.devicePixelRatio = 2;
        t.view.padding = const FakeViewPadding(top: 48, bottom: 32);
        addTearDown(t.view.reset);
        await t.pumpWidget(WorkTalkApp(talk: talk, voice: voice, checkUpdates: false));
        await settle(t);
        expect(find.byKey(const Key('start')), findsOneWidget);
        await t.tap(find.byKey(const Key('start')));
        await settle(t);
        expect(find.text(words[lang]!['app']!), findsOneWidget);

        for (final topic in talk.topics.where((x) => x.id != 'answers')) {
          await t.scrollUntilVisible(find.byKey(Key('topic-${topic.id}')), 80, scrollable: find.byType(Scrollable).first);
          await settle(t, 400);
          await t.tap(find.byKey(Key('topic-${topic.id}')));
          await settle(t);
          final first = topic.phrases.first;
          await t.tap(find.byKey(Key('say-${first.id}')));
          await settle(t, 200);
          expect(voice.said.last, (talk.theirs, talk.their(first)));
          await t.tap(find.byKey(Key('add-${first.id}')));
          await settle(t, 200);
          await t.drag(find.byType(Scrollable).last, const Offset(0, -900));
          await settle(t);
          await t.drag(find.byType(Scrollable).last, const Offset(0, 1800));
          await settle(t);
          await t.tap(find.byKey(Key('phrase-${first.id}')));
          await settle(t);
          expect(find.byKey(const Key('theirs')), findsOneWidget);
          if (guide(talk, first) case final String g) expect(find.text(g), findsOneWidget);
          await goBack(t);
          await settle(t);
          await goBack(t);
          await settle(t);
        }
        expect(talk.today.length, 13);

        // Longest phrase, saved and answered; then a phone without a voice.
        await t.drag(find.byType(Scrollable).first, const Offset(0, 3000));
        await settle(t);
        await t.enterText(find.byKey(const Key('search')), talk.my(talk['allergy']).split(' ').last);
        await settle(t);
        await t.scrollUntilVisible(find.byKey(const Key('phrase-allergy')), 80, scrollable: find.byType(Scrollable).first);
        await settle(t);
        await t.tap(find.byKey(const Key('phrase-allergy')));
        await settle(t);
        await t.tap(find.byKey(const Key('save')));
        await settle(t, 200);
        expect(talk.saved, ['allergy']);
        await t.scrollUntilVisible(find.byKey(const Key('a-howmany')), 80, scrollable: find.byType(Scrollable).last);
        await settle(t);
        voice.works = false;
        await t.tap(find.byKey(const Key('a-howmany')));
        await settle(t);
        expect(voice.said.last, (talk.mine, talk.myAnswer(talk['howmany'])));
        expect(find.text(words[lang]!['noVoice']!), findsOneWidget);
        await settle(t, 7000);
        await goBack(t);
        await settle(t);
        await t.drag(find.byType(Scrollable).first, const Offset(0, 6000));
        await settle(t);
        await t.enterText(find.byKey(const Key('search')), '');
        await settle(t);

        await t.drag(find.byType(Scrollable).first, const Offset(0, 3000));
        await settle(t);
        await t.tap(find.byKey(const Key('today')));
        await settle(t);
        await t.tap(find.byKey(Key('task-${talk.today.keys.first}')));
        await settle(t, 300);
        expect(talk.today.values.first, isTrue);
        await t.tap(find.byKey(const Key('today-clear')));
        await settle(t);
        expect(talk.today, isEmpty);
        await goBack(t);
        await settle(t);

        // Handing the phone over turns the whole app round.
        final other = talk.theirs;
        await t.tap(find.byKey(const Key('swap')));
        await settle(t);
        expect(find.text(words[other]!['app']!), findsOneWidget);
        await t.tap(find.byKey(const Key('pair-mine')));
        await settle(t);
        await t.tap(find.byKey(const Key('start')));
        await settle(t);
        expect(find.byKey(const Key('swap')), findsOneWidget);
        await t.pumpWidget(const SizedBox());
        await settle(t, 300);
      });
    }
  }
}
