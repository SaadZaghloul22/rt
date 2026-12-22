import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:squishy/game/shelf.dart';
import 'package:squishy/game/snacks.dart';
import 'package:squishy/game/warp.dart';
import 'package:squishy/main.dart';

Future<void> settle(WidgetTester t, [int steps = 7]) async {
  for (var i = 0; i < steps; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final cairo = FontLoader('Cairo');
    for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
    }
    await cairo.load();
  });

  test('foam: moves under a finger, never blows up, and comes back to rest', () {
    final w = Warp();
    const probe = Offset(.4, .1);
    expect(w.apply(probe), probe);
    final p = Press(Offset.zero);
    w.presses.add(p);
    for (var i = 0; i < 40; i++) {
      w.tick(1 / 60, 2);
    }
    expect(p.depth, greaterThan(.95));
    expect((w.apply(probe) - probe).distance, inInclusiveRange(.05, .4));
    p.pull = const Offset(.6, 0);
    for (final s in snacks) {
      for (final o in s.outline) {
        final q = w.apply(o);
        expect(q.dx.isFinite && q.dy.isFinite, isTrue);
        expect((q - o).distance, lessThan(.9));
      }
    }
    p.release();
    for (var i = 0; i < 60 * 4; i++) {
      w.tick(1 / 60, 2);
    }
    expect(w.still, isTrue);
    expect(w.apply(probe), probe);
  });

  test('every snack is a proper shape with its face inside', () {
    expect(snacks.length, 16);
    expect(snacks.map((s) => s.id).toSet().length, 16);
    for (final s in snacks) {
      final path = Path()..addPolygon(s.outline, true);
      final b = path.getBounds();
      expect(b.width, inInclusiveRange(1.5, 2.6), reason: s.id);
      expect(b.height, inInclusiveRange(1.1, 2.3), reason: s.id);
      expect(path.contains(s.face), isTrue, reason: s.id);
      expect(path.contains(s.face + const Offset(.28, 0)) && path.contains(s.face - const Offset(.28, 0)), isTrue, reason: s.id);
    }
  });

  test('boxes always give something new until the shelf is full, and progress is kept', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final shelf = Shelf(prefs, Random(2));
    expect(shelf.open(), isNull);
    final got = <String>{};
    while (!shelf.complete) {
      while (!shelf.canOpen) {
        shelf.squeezed();
      }
      final p = shelf.open()!;
      expect(got.add(p.key), isTrue);
      expect(shelf.points, greaterThanOrEqualTo(0));
      expect(shelf.current, p);
    }
    expect(got.length, Shelf.all.length - 1);
    for (var i = 0; i < 60; i++) {
      shelf.squeezed();
    }
    expect(shelf.canOpen, isFalse);
    final again = Shelf(prefs);
    expect(again.owned.length, Shelf.all.length);
    expect(again.current, shelf.current);
    expect(again.total, shelf.total);
  });

  for (final (label, size) in [('phone', const Size(412, 860)), ('small phone', const Size(320, 540))]) {
    testWidgets('squeeze, open a box and pick from the shelf on a $label', (t) async {
      SharedPreferences.setMockInitialValues({'points': 9, 'total': 9});
      final prefs = await SharedPreferences.getInstance();
      final shelf = Shelf(prefs, Random(1));
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(SquishyApp(shelf: shelf, checkUpdates: false));
      await settle(t);
      final c = t.getCenter(find.byKey(const Key('squishy')));

      // A tap too short to squeeze does not count.
      await t.tapAt(c);
      await t.pump(const Duration(milliseconds: 20));
      expect(shelf.points, 9);

      final a = await t.startGesture(c + const Offset(-40, 0), pointer: 11);
      final b = await t.startGesture(c + const Offset(40, 0), pointer: 12);
      await settle(t, 5);
      await a.moveBy(const Offset(-60, 10));
      await settle(t, 3);
      await a.up();
      await b.up();
      await settle(t, 2);
      expect(shelf.points, 11, reason: 'both fingers squeezed');
      final d = await t.startGesture(c, pointer: 13);
      await settle(t, 5);
      await d.up();
      await settle(t, 40);

      await t.tap(find.byKey(const Key('box')));
      await settle(t, 25);
      expect(t.widget<Text>(find.byKey(const Key('won'))).data, shelf.current.name);
      await t.tap(find.byKey(const Key('squeeze-it')));
      await settle(t);
      expect(t.widget<Text>(find.byKey(const Key('name'))).data, shelf.current.name);
      expect(shelf.points, 0);

      await t.tap(find.byKey(const Key('shelf')));
      await settle(t);
      expect(find.textContaining('2 من 48'), findsOneWidget);
      await t.tap(find.byKey(const Key('slot-sambousa:0')));
      await settle(t);
      expect(t.widget<Text>(find.byKey(const Key('name'))).data, 'سمبوسة');
    });
  }
}
