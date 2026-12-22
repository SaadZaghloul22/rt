import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:henna/art/bodies.dart';
import 'package:henna/art/henna.dart';
import 'package:henna/art/painter.dart';
import 'package:henna/art/pen.dart';
import 'package:henna/data/look.dart';
import 'package:henna/data/words.dart';
import 'package:henna/kit/kit.dart';
import 'package:henna/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test_shots/shot_kit.dart';

void main() {
  setUpAll(loadFonts);
  setUp(() => Lang.picked.value = null);

  test('every style works on every body, with and without a name', () {
    for (final style in styles) {
      for (final body in bodyIds) {
        for (var seed = 0; seed < 60; seed++) {
          for (final named in [false, true]) {
            final pen = compose(style, body, seed, named);
            final why = '$style $body $seed $named';
            final marks = [for (final s in pen.stages) ...s.marks];
            expect(marks.length, greaterThan(20), reason: why);
            expect(pen.stack, isEmpty, reason: why);
            for (final m in marks) {
              final b = m.path.getBounds();
              expect(b.isFinite, isTrue, reason: why);
              expect(b.left > -700 && b.right < 1500 && b.top > -700 && b.bottom < 2000, isTrue, reason: '$why $b');
              expect(m.width >= 0 && m.width < 30, isTrue, reason: why);
            }
            expect(pen.nameBox.length, named ? 4 : 0, reason: why);
            if (named) {
              expect(pen.nameBox[0], inInclusiveRange(200, 580), reason: why);
              expect(pen.nameBox[1], inInclusiveRange(300, 1000), reason: why);
              expect(pen.nameBox[2], greaterThan(80), reason: why);
              expect(pen.nameBox[3], greaterThan(40), reason: why);
            }
          }
        }
      }
    }
  });

  test('a design is always the same for its seed, and neighbours differ', () {
    String print(Pen p) => [for (final s in p.stages) for (final m in s.marks) m.path.getBounds().toString()].join();
    for (final style in styles) {
      final all = {for (var i = 0; i < 40; i++) print(compose(style, 'hand', i, false))};
      expect(print(compose(style, 'hand', 12, true)), print(compose(style, 'hand', 12, true)));
      expect(all.length, greaterThan(style == 'simple' ? 8 : 15), reason: style);
    }
  });

  test('every stage has a name and a tip in every language', () {
    final used = {
      'name',
      for (final style in styles)
        for (final body in bodyIds)
          for (var seed = 0; seed < 40; seed++)
            for (final named in [false, true])
              for (final s in compose(style, body, seed, named).stages) s.key,
      for (final l in lessons)
        for (final s in lesson(l).stages) s.key,
    };
    expect(spoken.toSet(), words.keys.toSet());
    for (final l in spoken) {
      expect(words[l]!.keys.toSet(), words['ar']!.keys.toSet(), reason: l);
      expect(words[l]!.values.every((v) => v.trim().isNotEmpty), isTrue, reason: l);
      for (final k in used) {
        expect(words[l]!['s_$k'], isNotNull, reason: '$l s_$k');
        expect(words[l]!['t_$k'], isNotNull, reason: '$l t_$k');
      }
      for (final id in [...styles, ...bodyIds, for (final x in lessons) 'l_$x']) {
        expect(words[l]![id], isNotNull, reason: '$l $id');
      }
      // Pakistani, Indian and Bangladeshi texts must not have slipped into one another.
      final scripts = {'ur': RegExp('[ऀ-ॿঀ-৿]'), 'hi': RegExp('[؀-ۿঀ-৿]'), 'bn': RegExp('[؀-ۿऀ-ॣ०-ॿ]'), 'ar': RegExp('[ٹڈڑںےہگچپ]')};
      if (scripts[l] != null) {
        for (final e in words[l]!.entries) {
          expect(scripts[l]!.hasMatch(e.value), isFalse, reason: '$l ${e.key}: ${e.value}');
        }
      }
    }
  });

  test('kept designs survive a restart and damaged ones are skipped', () async {
    SharedPreferences.setMockInitialValues({'kept': <String>['{"s":"indian","b":"palm","d":44,"n":"نورة","i":1,"k":3}', 'broken', '{"s":"nothing","b":"palm","d":1}'], 'ink': 99});
    final prefs = await SharedPreferences.getInstance();
    final shelf = Shelf(prefs);
    expect(shelf.kept.single.name, 'نورة');
    expect(shelf.ink, inks.length - 1);
    const look = Look(style: 'sudani', body: 'foot', seed: 7, name: 'Sara');
    shelf.toggle(look);
    expect(Shelf(prefs).kept, [look, shelf.kept.last]);
    shelf.toggle(look);
    expect(Shelf(prefs).kept.length, 1);
  });

  testWidgets('pictures to share are drawn', (t) async {
    await t.runAsync(() async {
      for (final g in [Ground.skin, Ground.paper]) {
        final png = await renderPicture(const Look(style: 'indian', body: 'hand', seed: 5, name: 'فاطمة'), 'Henna Artist', ground: g);
        expect(png.length, greaterThan(60000));
      }
    });
  });

  for (final lang in spoken) {
    for (final (label, size) in [('phone', const Size(412, 915)), ('small phone', const Size(320, 568))]) {
      testWidgets('$lang on a $label: wall, design, steps, photo, lessons, kept', (t) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        Lang.picked.value = lang;
        final shelf = Shelf(prefs);
        t.view.physicalSize = size * 2;
        t.view.devicePixelRatio = 2;
        t.view.padding = const FakeViewPadding(top: 48, bottom: 32);
        addTearDown(t.view.reset);
        await t.pumpWidget(HennaApp(shelf: shelf, checkUpdates: false, wall: 0));
        await settle(t);
        expect(find.text(words[lang]!['app']!), findsOneWidget);

        await t.tap(find.byKey(const Key('name')));
        await settle(t);
        await t.enterText(find.byKey(const Key('name-input')), 'Sara');
        await t.tap(find.byKey(const Key('name-ok')));
        await settle(t);
        expect(shelf.name, 'Sara');
        await tapOn(t, 'style-indian');
        await settle(t);
        expect(shelf.style, 'indian');

        await t.ensureVisible(find.byKey(const Key('design-0')));
        await settle(t);
        await t.tapAt(t.getTopLeft(find.byKey(const Key('design-0'))) + const Offset(30, 60));
        await settle(t);
        expect(find.byKey(const Key('canvas')), findsOneWidget);
        for (final s in styles) {
          await tapOn(t, 'pick-$s');
          await settle(t, 200);
        }
        await tapOn(t, 'place-foot');
        await settle(t, 200);
        await tapOn(t, 'skin-4');
        await settle(t, 200);
        expect(shelf.skin, 4);
        await tapOn(t, 'new');
        await settle(t, 200);
        await t.tap(find.byKey(const Key('heart')));
        await settle(t, 200);
        expect(shelf.kept.length, 1);

        await tapOn(t, 'steps');
        await settle(t);
        expect(find.byKey(const Key('steps-canvas')), findsOneWidget);
        await t.tap(find.byKey(const Key('next')));
        await settle(t, 200);
        await t.tap(find.byKey(const Key('play')));
        await settle(t, 9000);
        await t.pageBack();
        await settle(t);

        await tapOn(t, 'try');
        await settle(t);
        expect(find.byKey(const Key('try-camera')), findsOneWidget);
        await t.pageBack();
        await settle(t);
        await t.pageBack();
        await settle(t);

        await t.tap(find.byIcon(Icons.gesture_rounded));
        await settle(t);
        for (final l in lessons) {
          await t.scrollUntilVisible(find.byKey(Key('lesson-$l')), 80, scrollable: find.byType(Scrollable).last);
          await settle(t, 100);
          await t.tap(find.byKey(Key('lesson-$l')));
          await settle(t);
          expect(find.byKey(const Key('stage')), findsOneWidget);
          await t.pageBack();
          await settle(t);
        }
        await t.tap(find.byIcon(Icons.favorite_border_rounded).last);
        await settle(t);
        expect(find.byKey(const Key('kept-0')), findsOneWidget);
        await t.tap(find.byKey(const Key('settings')));
        await settle(t);
        await t.tap(find.byKey(const Key('language')));
        await settle(t);
        await t.tap(find.byKey(const Key('lang-en')));
        await settle(t);
        expect(find.text('Designs'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
        await settle(t, 300);
      });
    }
  }
}
