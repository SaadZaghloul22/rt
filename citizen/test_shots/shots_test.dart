// ignore_for_file: invalid_use_of_visible_for_testing_member
// Renders the store screens. Run by the CI screenshots job.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:citizen/data/bank.dart';
import 'package:citizen/data/study.dart';
import 'package:citizen/main.dart';
import 'package:citizen/screens/exam_screen.dart';
import 'package:citizen/services/voice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_kit.dart';

void main() {
  final bank = parseBank(File('assets/data/de.json').readAsStringSync(), File('assets/data/us.json').readAsStringSync());

  testWidgets('screenshots', (t) async {
    await t.runAsync(loadFonts);
    phone(t);
    // A learner who is well on the way.
    final box = <String, int>{};
    for (final q in bank.questions) {
      if (q.ofState && q.topic != 'BE') continue;
      final full = const {'BE', 'europe', 'votes', 'ddr'}.contains(q.topic);
      if (full || (int.tryParse(q.id) ?? 0) % 3 == 0) box[q.id] = 2;
    }
    for (final id in ['72', '86', '188']) {
      if (box[id] == null) box[id] = 1;
    }
    for (final c in bank.civics) {
      if (c.group == 's' || c.number % 3 != 0) box[c.id] = 2;
    }
    SharedPreferences.setMockInitialValues({
      'land': 'BE',
      'box': jsonEncode(box),
      'stamps': jsonEncode({'land': '2.12.2026', 'europe': '9.12.2026', 'votes': '14.12.2026', 'ddr': '20.12.2026', 's': '18.12.2026'}),
      'runs': <String>['de|29|33|20.12.2026', 'us|12|14|18.12.2026'],
    });
    final prefs = await SharedPreferences.getInstance();
    final study = Study(prefs, bank, now: () => DateTime(2026, 12, 22, 12));
    await t.pumpWidget(RepaintBoundary(key: shotKey, child: CitizenApp(study: study, voice: SilentVoice(), checkUpdates: false)));
    await settle(t);
    await shot(t, 'ar_01_home');

    // One question, answered, with a word opened.
    await tapOn(t, 'topic-state');
    await settle(t);
    while (find.textContaining('zuständig für die Auslegung').evaluate().isEmpty) {
      final next = find.byKey(const Key('next'));
      if (next.evaluate().isEmpty) {
        await t.tap(find.byKey(const Key('answer-0')));
        await settle(t, 200);
        continue;
      }
      await t.tap(next);
      await settle(t, 200);
    }
    await t.tapOnText(find.textRange.ofSubstring('Grundgesetzes'));
    await settle(t, 300);
    await t.tap(find.byKey(const Key('answer-2')));
    await settle(t);
    await shot(t, 'ar_02_question');
    await goBack(t);
    await settle(t);

    await tapOn(t, 'words');
    await settle(t);
    await shot(t, 'ar_05_words');
    await goBack(t);
    await settle(t);

    // The exam and its result.
    final questions = study.exam(Random(5));
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute<void>(builder: (_) => ExamScreen(study: study, voice: SilentVoice(), random: Random(5))));
    await settle(t);
    await t.tap(find.byKey(const Key('answer-0')));
    await settle(t);
    await shot(t, 'ar_03_exam');
    nav.pushReplacement(MaterialPageRoute<void>(
      builder: (_) => ExamResult(study: study, voice: SilentVoice(), questions: questions, answers: [for (final (i, q) in questions.indexed) i % 11 == 1 ? (q.right + 1) % 4 : q.right]),
    ));
    await settle(t);
    await shot(t, 'ar_04_result');
    await tapOn(t, 'finish');
    await settle(t);

    await t.scrollUntilVisible(find.byKey(const Key('america')), -300, scrollable: find.byType(Scrollable).first);
    await settle(t);
    await t.tap(find.byKey(const Key('america')));
    await settle(t);
    await t.drag(find.byType(Scrollable).first, const Offset(0, 900));
    await settle(t);
    await shot(t, 'ar_07_america');
    await tapOn(t, 'topic-a');
    await settle(t);
    while (find.textContaining('What is the rule of law').evaluate().isEmpty) {
      await t.tap(find.byKey(const Key('show')));
      await settle(t, 200);
      await t.tap(find.byKey(const Key('yes')));
      await settle(t, 200);
      if (find.byKey(const Key('finish')).evaluate().isNotEmpty) break;
    }
    if (find.byKey(const Key('show')).evaluate().isNotEmpty) {
      await t.tap(find.byKey(const Key('show')));
      await settle(t);
    }
    await shot(t, 'ar_06_card');
    await t.pumpWidget(const SizedBox());
    await settle(t, 300);
    phoneOff();
  });
}
