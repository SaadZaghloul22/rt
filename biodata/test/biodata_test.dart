import 'dart:convert';
import 'dart:typed_data';

import 'package:biodata/art/paper.dart';
import 'package:biodata/data/bio.dart';
import 'package:biodata/data/words.dart';
import 'package:biodata/kit/kit.dart';
import 'package:biodata/main.dart';
import 'package:biodata/services/export.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import '../test_shots/shot_kit.dart';

final day = DateTime(2026, 12, 22);

/// A plain picture instead of anybody's face.
final Uint8List face = img.encodePng(img.Image(width: 60, height: 80)..clear(img.ColorRgb8(200, 180, 160)));

Bio full(String lang, int design) {
  final b = sample(lang, design: design);
  for (final s in sections.values) {
    for (final f in s) {
      b.values.putIfAbsent(f, () => 'Test $f 123');
    }
  }
  b.values['company'] = 'A company with quite a long name that needs a second line';
  b.values['about'] = '${b.values['about']} ' * 3;
  b.extra['personal'] = const [Line('Hobbies', 'Reading, walking'), Line('', 'A line without a title')];
  return b;
}

void main() {
  setUpAll(loadFonts);
  setUp(() => Lang.picked.value = null);

  test('every text exists in every language', () {
    for (final (name, table) in [('words', words), ('labels', labels)]) {
      expect(table.keys.toSet(), spoken.toSet(), reason: name);
      for (final l in spoken) {
        expect(table[l]!.keys.toSet(), table['en']!.keys.toSet(), reason: '$name $l');
        expect(table[l]!.values.every((v) => v.trim().isNotEmpty), isTrue, reason: '$name $l');
      }
    }
    for (final l in spoken) {
      expect(answers[l]!.keys.toSet(), answers['en']!.keys.toSet(), reason: l);
      for (final e in sections.entries) {
        expect(labels[l]!['s_${e.key}'], isNotNull);
        for (final f in e.value) {
          expect(labels[l]![f], isNotNull, reason: '$l $f');
        }
      }
      // Scripts must not have slipped into one another.
      final foreign = {'ur': RegExp('[ऀ-ॿঀ-৿]'), 'hi': RegExp('[؀-ۿঀ-৿]'), 'bn': RegExp('[؀-ۿऀ-ॣ०-ॿ]'), 'ar': RegExp('[ٹڈڑںےہگچپ]'), 'en': RegExp('[؀-ۿऀ-৿]'), 'id': RegExp('[؀-ۿऀ-৿]')}[l]!;
      for (final v in [...words[l]!.values, ...labels[l]!.values, for (final a in answers[l]!.values) ...a, ...sample(l).values.values]) {
        expect(foreign.hasMatch(v), isFalse, reason: '$l: $v');
      }
    }
  });

  test('ages and dates', () {
    final b = Bio(id: '1', lang: 'en', values: {'dob': '1999-12-23'});
    expect(b.age(day), 26);
    expect(b.age(DateTime(2026, 12, 23)), 27);
    expect(b.shown('dob', day), '23-12-1999 (26 years)');
    b.values['dob'] = 'nonsense';
    expect(b.age(day), isNull);
    expect(b.linesOf('personal'), isEmpty);
  });

  test('what was written survives a restart; damaged entries are skipped', () async {
    SharedPreferences.setMockInitialValues({'bios': <String>['broken', '{"id":"7","lang":"xx","values":{"name":"Omar"},"extra":{"family":[["Uncles","3"],["bad"]]}}']});
    final prefs = await SharedPreferences.getInstance();
    final desk = Desk(prefs);
    expect(desk.bios.single['name'], 'Omar');
    expect(desk.bios.single.lang, 'en');
    expect(desk.bios.single.extra['family']!.length, 1);
    final b = desk.create('ur')
      ..values['name'] = 'عائشہ'
      ..design = 4;
    desk
      ..save()
      ..setPhoto(b, face);
    final again = Desk(prefs);
    expect(again.bios.first['name'], 'عائشہ');
    expect(again.bios.first.design, 4);
    expect(again.photo(again.bios.first), face);
    again.copy(again.bios.first);
    expect(again.bios.length, 3);
    expect(again.photo(again.bios.first), face);
    again.delete(again.bios.first);
    expect(Desk(prefs).bios.length, 2);
  });

  test('file names are safe', () {
    expect(fileName('Ayesha  Rahman'), 'Ayesha-Rahman-Biodata');
    expect(fileName('a/b:c?'), 'a-b-c-Biodata');
    expect(fileName('  '), 'Biodata');
    expect(fileName('عائشہ رحمان'), 'عائشہ-رحمان-Biodata');
  });

  testWidgets('a full page fits on one sheet in every design and language', (t) async {
    t.view.physicalSize = const Size(1200, 1700);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    for (final lang in spoken) {
      for (var d = 0; d < designs.length; d++) {
        for (final photo in [null, face]) {
          await t.pumpWidget(MaterialApp(home: Center(child: FittedBox(child: Paper(bio: full(lang, d), photo: photo, now: day)))));
          await t.pump();
          expect(t.takeException(), isNull, reason: '$lang $d');
          for (final fit in t.renderObjectList<RenderFit>(find.byType(FitPage))) {
            expect(fit.child!.size.height * fit.scale, lessThanOrEqualTo(fit.size.height + .5), reason: '$lang $d scale ${fit.scale}');
            expect(fit.scale, greaterThan(.5), reason: '$lang $d');
          }
        }
      }
    }
  });

  testWidgets('an empty and a very short page are fine too', (t) async {
    for (var d = 0; d < designs.length; d++) {
      for (final values in [<String, String>{}, {'name': 'Omar', 'phone': '1'}]) {
        await t.pumpWidget(MaterialApp(home: Center(child: FittedBox(child: Paper(bio: Bio(id: '1', lang: 'en', design: d, values: values))))));
        expect(t.takeException(), isNull);
      }
    }
  });

  testWidgets('the picture and the PDF are real files', (t) async {
    final key = GlobalKey();
    await t.pumpWidget(MaterialApp(home: Center(child: FittedBox(child: RepaintBoundary(key: key, child: Paper(bio: full('bn', 2), now: day))))));
    await t.pump();
    await t.runAsync(() async {
      final jpg = await pagePicture(key);
      final picture = img.decodeJpg(jpg!)!;
      expect(picture.width, closeTo(595 * 3.6, 2));
      expect(picture.height, closeTo(842 * 3.6, 2));
      final pdf = await pagePdf(jpg, 'Test');
      expect(latin1.decode(pdf.sublist(0, 5)), '%PDF-');
      expect(pdf.length, greaterThan(jpg.length));
      expect(pdf.length, lessThan(4 << 20));
    });
  });

  for (final lang in spoken) {
    for (final (label, size) in [('phone', const Size(412, 915)), ('small phone', const Size(320, 568))]) {
      testWidgets('$lang on a $label: write, look, change the design, delete', (t) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        Lang.picked.value = lang;
        final desk = Desk(prefs);
        t.view.physicalSize = size * 2;
        t.view.devicePixelRatio = 2;
        t.view.padding = const FakeViewPadding(top: 48, bottom: 32);
        addTearDown(t.view.reset);
        await t.pumpWidget(BiodataApp(desk: desk, checkUpdates: false));
        await settle(t);
        expect(find.text(words[lang]!['app']!), findsOneWidget);

        // Leaving an untouched form keeps nothing.
        await tapOn(t, 'make');
        await settle(t);
        await goBack(t);
        await settle(t);
        expect(desk.bios, isEmpty);

        await tapOn(t, 'make');
        await settle(t);
        expect(desk.bios.single.lang, lang);
        Future<void> see(String key) async {
          await t.scrollUntilVisible(find.byKey(Key(key)), 120, scrollable: find.descendant(of: find.byKey(const Key('form')), matching: find.byType(Scrollable)).first);
          await settle(t, 200);
        }

        await see('f-name');
        await t.enterText(find.byKey(const Key('f-name')), 'Omar Farooq');
        await see('a-marital-0');
        await t.tap(find.byKey(const Key('a-marital-0')));
        await settle(t, 200);
        expect(desk.bios.single['marital'], answers[lang]!['marital']!.first);
        await see('add-family');
        await t.tap(find.byKey(const Key('add-family')));
        await settle(t);
        await t.enterText(find.byKey(const Key('line-label')), 'Uncles');
        await t.enterText(find.byKey(const Key('line-value')), '3');
        await t.tap(find.byKey(const Key('line-ok')));
        await settle(t);
        expect(desk.bios.single.extra['family']!.single.value, '3');
        await see('f-about');
        await t.enterText(find.byKey(const Key('f-about')), 'Kind');
        await settle(t, 200);

        await t.tap(find.byKey(const Key('open-page')));
        await settle(t);
        expect(find.byKey(const Key('paper')), findsOneWidget);
        await t.tap(find.byKey(const Key('design-1')));
        await settle(t);
        expect(desk.bios.single.design, 1);
        await goBack(t);
        await settle(t);
        await goBack(t);
        await settle(t);
        expect(Desk(prefs).bios.single['name'], 'Omar Farooq');

        await t.ensureVisible(find.byKey(const Key('bio-0')));
        await settle(t);
        await t.tap(find.descendant(of: find.byKey(const Key('bio-0')), matching: find.byType(PopupMenuButton<String>)));
        await settle(t);
        await t.tap(find.text(words[lang]!['delete']!).last);
        await settle(t);
        await t.tap(find.byKey(const Key('delete-yes')));
        await settle(t);
        expect(desk.bios, isEmpty);
        await tapOn(t, 'sample-0');
        await settle(t);
        expect(find.byKey(const Key('pdf')), findsOneWidget);
        await t.pumpWidget(const SizedBox());
        await settle(t, 300);
      });
    }
  }
}
