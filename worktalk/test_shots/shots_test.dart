// ignore_for_file: invalid_use_of_visible_for_testing_member
// Renders the store screens. Run by the CI screenshots job.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:worktalk/data/phrases.dart';
import 'package:worktalk/data/words.dart';
import 'package:worktalk/kit/kit.dart';
import 'package:worktalk/main.dart';
import 'package:worktalk/services/voice.dart';

import 'shot_kit.dart';

void main() {
  final topics = parseTopics(File('assets/data/phrases.txt').readAsStringSync());
  const partner = {'ar': 'bn', 'bn': 'ar', 'hi': 'ar', 'ur': 'ar', 'id': 'ar', 'fil': 'ar', 'en': 'ar'};
  for (final lang in spoken) {
    testWidgets('screenshots $lang', (t) async {
      await t.runAsync(loadFonts);
      phone(t);
      SharedPreferences.setMockInitialValues({
        'mine': lang,
        'theirs': partner[lang]!,
        'ready': true,
        'themWoman': lang == 'ar',
        'today': <String>['+dishes', '+trash', 'iron', 'fromschool', 'plants', 'lunch'],
      });
      final prefs = await SharedPreferences.getInstance();
      final talk = Talk(prefs, topics, fallback: lang);
      Lang.picked.value = lang;
      await t.pumpWidget(RepaintBoundary(key: shotKey, child: WorkTalkApp(talk: talk, voice: SilentVoice(), checkUpdates: false)));
      await settle(t);
      await shot(t, '${lang}_01_home');
      await tapOn(t, 'topic-${lang == 'ar' ? 'clean' : 'pay'}');
      await settle(t);
      await shot(t, '${lang}_02_topic');
      await tapOn(t, 'phrase-${lang == 'ar' ? 'room' : 'callhome'}');
      await settle(t);
      await shot(t, '${lang}_03_show');
      await t.scrollUntilVisible(find.byKey(const Key('a-a_help')), 80, scrollable: find.byType(Scrollable).last);
      await settle(t);
      await t.tap(find.byKey(const Key('a-yes')));
      await settle(t);
      await shot(t, '${lang}_04_answer');
      await goBack(t);
      await settle(t);
      await goBack(t);
      await settle(t);
      await t.tap(find.byKey(const Key('today')));
      await settle(t);
      await shot(t, '${lang}_05_today');
      await t.pumpWidget(const SizedBox());
      await settle(t, 300);
      phoneOff();
    });
  }
}
