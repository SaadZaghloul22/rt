import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haircut/data/shapes.dart';
import 'package:haircut/data/state.dart';
import 'package:haircut/data/styles.dart';
import 'package:haircut/kit/kit.dart';
import 'package:haircut/main.dart';
import 'package:haircut/screens/measure_screen.dart';
import 'package:haircut/services/face_reader.dart';
import 'package:haircut/widgets/portrait.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NoReader implements FaceReader {
  @override
  Future<FaceFound> read(String path, Size photo) async => const FaceFound(FaceLines.middle, detected: false);
}

Future<void> settle(WidgetTester t, [int steps = 7]) async {
  for (var i = 0; i < steps; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

FaceMeasures face(double length, double f, double c, double j) => FaceMeasures(length: length, forehead: f, cheeks: c, jaw: j);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final cairo = FontLoader('Cairo');
    for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
    }
    await cairo.load();
  });

  test('typical measures give the expected shape', () {
    expect(face(1.45, .90, 1, .82).shape, FaceShape.oval);
    expect(face(1.18, .90, 1, .84).shape, FaceShape.round);
    expect(face(1.25, .95, 1, .95).shape, FaceShape.square);
    expect(face(1.70, .93, 1, .88).shape, FaceShape.oblong);
    expect(face(1.42, 1, .97, .76).shape, FaceShape.heart);
    expect(face(1.45, .82, 1, .76).shape, FaceShape.diamond);
    expect(face(1.38, .80, .94, 1).shape, FaceShape.triangle);
    // The unit does not matter.
    for (final k in [.01, 1.0, 900.0]) {
      expect(face(1.45 * k, .90 * k, k, .82 * k).shape, FaceShape.oval);
    }
  });

  test('all seven shapes can come out of plausible faces', () {
    final seen = <FaceShape>{};
    for (var l = 1.1; l < 1.8; l += .05) {
      for (var f = .78; f <= 1; f += .03) {
        for (var j = .7; j <= 1; j += .03) {
          seen.add(face(l, f, 1, j).shape);
        }
      }
    }
    expect(seen, FaceShape.values.toSet());
  });

  test('reads the widths off an outline', () {
    // An ellipse 0.4 wide and 0.6 high around the middle of the photo.
    final oval = [for (var i = 0; i < 36; i++) Offset(.5 + .2 * sin(i * pi / 18), .5 - .3 * cos(i * pi / 18))];
    final l = FaceLines.fromOutline(oval)!;
    expect(l.chin, closeTo(.8, .01));
    expect(l.top, closeTo(.14, .01), reason: 'moved up towards the hairline');
    expect(l.cheekR - l.cheekL, closeTo(.4, .02));
    expect(l.foreheadR - l.foreheadL, lessThan(l.cheekR - l.cheekL));
    expect(l.jawR - l.jawL, lessThan(l.cheekR - l.cheekL));
    expect(FaceLines.fromOutline(const [Offset.zero]), isNull);
  });

  test('every shape has complete advice made of known styles', () {
    expect(advice.keys.toSet(), FaceShape.values.toSet());
    for (final a in advice.values) {
      for (final k in Kind.values) {
        final men = a.of(k, woman: false), women = a.of(k, woman: true);
        for (final list in [men, women]) {
          expect(list.length, greaterThanOrEqualTo(2));
          expect(list.map((e) => e.$1).toSet().length, list.length);
          for (final (id, why) in list) {
            expect(stylesById[id]?.kind, k, reason: id);
            expect(why, isNotEmpty);
          }
        }
      }
      expect(a.of(Kind.hair, woman: false).every((e) => menHair.any((s) => s.id == e.$1)), isTrue);
      expect(a.of(Kind.hair, woman: true).every((e) => womenHair.any((s) => s.id == e.$1)), isTrue);
    }
    // Nothing drawn that is never suggested.
    final used = {for (final a in advice.values) for (final k in Kind.values) ...[...a.of(k, woman: false), ...a.of(k, woman: true)].map((e) => e.$1)};
    expect(stylesById.keys.toSet().difference(used), isEmpty);
  });

  test('every drawing works for every shape', () {
    for (final shape in FaceShape.values) {
      for (final s in stylesById.values) {
        final recorder = ui.PictureRecorder();
        Portrait(
          shape,
          Person(woman: s.kind == Kind.scarf),
          hair: s.kind == Kind.hair ? s.id : null,
          beard: s.kind == Kind.beard ? s.id : null,
          scarf: s.kind == Kind.scarf ? s.id : null,
          glasses: s.kind == Kind.glasses ? s.id : null,
        ).paint(Canvas(recorder), const Size(200, 240));
        recorder.endRecording().dispose();
      }
    }
  });

  for (final (label, size) in [('phone', const Size(412, 860)), ('small phone', const Size(320, 540))]) {
    testWidgets('pick a shape and walk through the suggestions on a $label', (t) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final look = LookState(prefs);
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(HaircutApp(look: look, reader: NoReader(), checkUpdates: false));
      await settle(t);

      Future<void> tapKey(String key) async {
        final f = find.byKey(Key(key));
        final page = find.byType(Scrollable).first;
        for (final step in [120.0, -120.0]) {
          for (var i = 0; i < 25 && f.evaluate().isEmpty; i++) {
            await t.drag(page, Offset(0, -step), warnIfMissed: false);
            await t.pump(const Duration(milliseconds: 50));
          }
        }
        await t.ensureVisible(f);
        await t.pump();
        await t.tap(f);
        await settle(t);
      }

      await tapKey('shape-round');
      expect(find.text('وشك دائري'), findsOneWidget);
      expect(prefs.getString('shape'), 'round');
      await tapKey('style-pomp');
      expect(find.text('تقول إيه للحلاق'), findsOneWidget);
      await t.binding.handlePopRoute();
      await settle(t);
      await tapKey('kind-beard');
      expect(find.text('دقن أطول من تحت'), findsOneWidget);
      await t.tap(find.text('حريمي').hitTestable().first);
      await settle(t);
      expect(look.person.woman, isTrue);
      expect(find.byKey(const Key('kind-beard')), findsNothing);
      await tapKey('kind-scarf');
      expect(find.text('لفة عالية من فوق'), findsOneWidget);
      await tapKey('change');
      await tapKey('pick-square');
      expect(find.text('وشك مربع'), findsOneWidget);
    });
  }

  testWidgets('dragging the lines changes the answer', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(824, 1720);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final png = File('store/icon.png').readAsBytesSync();
    FaceShape? answer;
    await t.pumpWidget(KitApp(
      info: appInfo,
      checkUpdates: false,
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () async => answer = await Navigator.of(c).push(MaterialPageRoute<FaceShape>(
            builder: (_) => MeasureScreen(photo: MemoryImage(png), size: const Size(600, 800), found: const FaceFound(FaceLines.middle, detected: false), person: const Person()),
          )),
          child: const Text('go'),
        ),
      ),
    ));
    await t.tap(find.text('go'));
    await settle(t);
    expect(find.textContaining('ملقيناش وش واضح'), findsOneWidget);
    final box = t.getRect(find.byKey(const Key('photo')));
    String guess() => t.widget<Text>(find.byKey(const Key('guess'))).data!;
    // Pull the chin down: the face gets long.
    await t.dragFrom(Offset(box.left + box.width * .5, box.top + box.height * FaceLines.middle.chin), Offset(0, box.height * .2));
    await settle(t, 3);
    expect(guess(), FaceShape.oblong.label);
    await t.tap(find.byKey(const Key('done')));
    await settle(t);
    expect(answer, FaceShape.oblong);
  });
}
