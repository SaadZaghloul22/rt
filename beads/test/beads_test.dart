import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:beads/data/beads.dart';
import 'package:beads/data/pattern.dart';
import 'package:beads/data/words.dart';
import 'package:beads/kit/kit.dart';
import 'package:beads/main.dart';
import 'package:beads/screens/photo_screen.dart';
import 'package:beads/services/convert.dart';
import 'package:beads/services/export.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test_shots/shot_kit.dart';

final brands = parseBrands(File('assets/data/beads.txt').readAsStringSync());
final ready = parseReady(File('assets/data/patterns.txt').readAsStringSync());

/// A drawn "photo": sky, sun, grass and a red ball, on a white margin.
Future<Photo> scene([int w = 600, int h = 600]) async {
  final recorder = ui.PictureRecorder();
  final c = Canvas(recorder);
  c.drawRect(Rect.fromLTWH(0, 0, w * 1.0, h * 1.0), Paint()..color = const Color(0xFFFFFFFF));
  c.drawCircle(Offset(w / 2, h / 2), min(w, h) * .4, Paint()..color = const Color(0xFFD02020));
  c.drawCircle(Offset(w / 2, h / 2), min(w, h) * .15, Paint()..color = const Color(0xFF2050C0));
  final image = await recorder.endRecording().toImage(w, h);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  return Photo.open(png!.buffer.asUint8List());
}

void main() {
  setUpAll(loadFonts);
  setUp(() => Lang.picked.value = null);

  test('every text exists in every language', () {
    expect(words.keys.toSet(), spoken.toSet());
    for (final l in spoken) {
      expect(words[l]!.keys.toSet(), words['en']!.keys.toSet(), reason: l);
      expect(words[l]!.values.every((v) => v.trim().isNotEmpty), isTrue, reason: l);
      for (final r in ready) {
        expect(words[l]!['p_${r.id}'], isNotNull, reason: '$l ${r.id}');
      }
    }
  });

  test('CIEDE2000 matches the published check values', () {
    // Pairs 1, 7, 13, 17, 24 and 34 of Sharma, Wu and Dalal (2005).
    for (final (a, b, d) in const [
      ([50.0, 2.6772, -79.7751], [50.0, 0.0, -82.7485], 2.0425),
      ([50.0, 0.0, 0.0], [50.0, -1.0, 2.0], 2.3669),
      ([50.0, 2.49, -.001], [50.0, -2.49, .0011], 7.2195),
      ([50.0, 2.5, 0.0], [73.0, 25.0, -18.0], 27.1492),
      ([50.0, 2.5, 0.0], [50.0, 3.2592, .335], 1.0),
      ([2.0776, .0795, -1.135], [.9033, -.0636, -.5514], .9082),
    ]) {
      expect(apart(a, b), closeTo(d, .0002), reason: '$a $b');
      expect(apart(b, a), closeTo(d, .0002));
    }
  });

  test('brands and ready patterns are complete', () {
    expect(brands.length, 8);
    for (final b in brands) {
      expect(b.beads.length, greaterThan(25), reason: b.id);
      expect(b.beads.map((x) => x.code).toSet().length, b.beads.length, reason: b.id);
      expect(b.beads.every((x) => x.short.isNotEmpty && x.short.length <= 3), isTrue, reason: b.id);
      expect(b.beads[b.nearestRgb(0xFFFFFF)].lab[0], greaterThan(88), reason: b.id);
      expect(b.beads[b.nearestRgb(0x000000)].lab[0], lessThan(30), reason: b.id);
      final red = b.beads[b.nearestRgb(0xC81E1E)].lab;
      expect(red[1], greaterThan(35), reason: b.id);
    }
    expect(ready.length, 28);
    for (final r in ready) {
      expect(r.rgb.length, peg * peg, reason: r.id);
      for (final b in brands) {
        final p = r.on(b);
        expect(p.total, greaterThan(80), reason: r.id);
        expect(p.counts.fold(0, (n, e) => n + e.value), p.total);
        expect(p.cells.every((c) => c < 0 || !b.beads[c].special), isTrue);
      }
    }
  });

  testWidgets('a photo becomes the right beads', (t) async {
    await t.runAsync(() async {
      final photo = await scene();
      final whole = Rect.fromLTWH(0, 0, photo.width * 1.0, photo.height * 1.0);
      for (final b in brands) {
        for (final o in const [Options(w: 29, h: 29), Options(w: 29, h: 29, crisp: true), Options(w: 58, h: 58, soft: true, colours: 5)]) {
          final p = convert(photo, whole, b, o);
          expect(p.cells.length, o.w * o.h);
          expect(p.total, o.w * o.h);
          expect(p.counts.length, lessThanOrEqualTo(o.colours));
          final middle = b.beads[p.at(o.w ~/ 2, o.h ~/ 2)].lab, ring = b.beads[p.at(o.w ~/ 4, o.h ~/ 2)].lab, corner = b.beads[p.at(0, 0)].lab;
          expect(middle[2], lessThan(-15), reason: '${b.id} blue');
          expect(ring[1], greaterThan(30), reason: '${b.id} red');
          expect(corner[0], greaterThan(85), reason: '${b.id} white');
        }
        final cut = convert(photo, whole, b, const Options(w: 29, h: 29, cut: true));
        expect(cut.at(0, 0), -1);
        expect(cut.at(14, 14), greaterThanOrEqualTo(0));
        expect(cut.total, inInclusiveRange(380, 480), reason: '${b.id} ${cut.total}');
        expect(convert(photo, whole, b, const Options(w: 29, h: 29, colours: 2)).counts.length, 2);
      }
      // A frame hanging over the edge leaves empty pegs, not a crash.
      final over = convert(photo, const Rect.fromLTWH(-300, -300, 600, 600), brands.first, const Options(w: 29, h: 29));
      expect(over.at(0, 0), -1);
      expect(over.at(28, 28), greaterThanOrEqualTo(0));
      final watch = Stopwatch()..start();
      convert(photo, whole, brands[3], const Options(w: 116, h: 116, colours: 48));
      debugPrint('largest conversion: ${watch.elapsedMilliseconds} ms');
      expect(watch.elapsedMilliseconds, lessThan(4000));
    });
  });

  test('editing: pour, flip, other beads', () {
    final p = ready.firstWhere((r) => r.id == 'heart').on(brands.first);
    final before = List.of(p.cells);
    p.flip();
    p.flip();
    expect(p.cells, before);
    expect(p.pour(0, 0, 5), isTrue);
    expect(p.pour(0, 0, 5), isFalse);
    expect(p.at(28, 28), 5);
    expect(p.at(14, 14), before[14 * 29 + 14]);
    final total = p.total;
    p.rebrand(brands[0], brands[1]);
    expect(p.brand, 'perler');
    expect(p.total, total);
    expect(p.cells.every((c) => c < brands[1].beads.length), isTrue);
  });

  test('patterns survive a restart; damaged ones are skipped', () async {
    SharedPreferences.setMockInitialValues({'mine': <String>['1', '2', '3'], 'p_1': 'broken', 'p_2': '{"id":"2","w":2,"h":2,"b":"hama","c":"AAAA"}', 'brand': 'nothing'});
    final prefs = await SharedPreferences.getInstance();
    final box = Box(prefs, brands, ready);
    expect(box.mine, isEmpty);
    expect(box.brand.id, 'hama');
    final p = ready[3].on(brands[3])..title = 'Pilz';
    p.done.add(p.counts.first.key);
    box
      ..save(p)
      ..brand = brands[2];
    final again = Box(prefs, brands, ready);
    expect(again.brand.id, 'artkal_s');
    expect(again.mine.single.cells, p.cells);
    expect(again.mine.single.title, 'Pilz');
    expect(again.mine.single.done, p.done);
    again.delete(again.mine.single);
    expect(Box(prefs, brands, ready).mine, isEmpty);
  });

  testWidgets('pictures and real-size sheets are real files', (t) async {
    await t.runAsync(() async {
      final photo = await scene(900, 600);
      final p = convert(photo, const Rect.fromLTWH(0, 0, 900, 600), brands.first, const Options(w: 58, h: 29, colours: 30));
      final png = await beadPng(p, brands.first);
      expect(png.length, greaterThan(20000));
      for (final l in spoken) {
        final pdf = await beadPdf(p, brands.first, words[l]!, title: 'Test');
        expect(latin1.decode(pdf.sublist(0, 5)), '%PDF-');
        expect('/Type/Page\\b|/Type /Page\\b'.isNotEmpty && RegExp(r'/Type\s*/Page[^s]').allMatches(latin1.decode(pdf)).length >= 3, isTrue, reason: 'overview and two boards');
        if (l == 'en') File('build/test-beads.pdf')..createSync(recursive: true)..writeAsBytesSync(pdf);
      }
    });
  });

  for (final lang in spoken) {
    for (final (label, size) in [('phone', const Size(412, 915)), ('small phone', const Size(320, 568))]) {
      testWidgets('$lang on a $label: photo, word, ready pattern, editing', (t) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        Lang.picked.value = lang;
        final box = Box(prefs, brands, ready);
        t.view.physicalSize = size * 2;
        t.view.devicePixelRatio = 2;
        t.view.padding = const FakeViewPadding(top: 48, bottom: 32);
        addTearDown(t.view.reset);
        await t.pumpWidget(BeadsApp(box: box, checkUpdates: false));
        await settle(t);
        expect(find.text(words[lang]!['app']!), findsOneWidget);

        // The photo screen, opened the way the picker would.
        final photo = (await t.runAsync(() => scene(900, 600)))!;
        final nav = t.state<NavigatorState>(find.byType(Navigator).first);
        nav.push(MaterialPageRoute<void>(builder: (_) => PhotoScreen(box: box, photo: photo)));
        await settle(t);
        expect(find.byKey(const Key('preview')), findsOneWidget);
        await t.drag(find.byKey(const Key('frame')), const Offset(30, 20));
        await settle(t);
        await t.tap(find.byKey(const Key('size-1')));
        await settle(t);
        await t.scrollUntilVisible(find.byKey(const Key('soft')), 100, scrollable: find.byType(Scrollable).first);
        await settle(t);
        for (final k in ['cut', 'crisp', 'soft']) {
          await t.tap(find.byKey(Key(k)));
          await settle(t, 300);
        }
        await t.tap(find.byKey(const Key('make')));
        await settle(t);
        expect(box.mine.single.w, 58);
        expect(find.byKey(const Key('board')), findsOneWidget);
        await goBack(t);
        await settle(t);

        // A ready pattern: draw, undo, fill, follow a colour, tick it off.
        await tapOn(t, 'ready-heart');
        await settle(t);
        final board = find.byKey(const Key('board'));
        await t.tap(find.byKey(const Key('tool-erase')));
        await settle(t, 200);
        await t.tapAt(t.getCenter(board));
        await settle(t, 200);
        final p = box.mine.first;
        expect(p.at(14, 14), -1);
        await t.tap(find.byKey(const Key('undo')));
        await settle(t, 200);
        expect(p.at(14, 14), isNot(-1));
        await t.tap(find.byKey(const Key('tool-fill')));
        await settle(t, 200);
        await t.tap(find.byKey(const Key('colour')));
        await settle(t);
        final offered = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('bead-'));
        expect(offered, findsWidgets);
        await t.tap(offered.hitTestable().first);
        await settle(t);
        expect(offered, findsNothing);
        await t.tapAt(t.getCenter(board));
        await settle(t, 200);
        final c = p.counts.first.key;
        final list = find.descendant(of: find.byKey(const Key('needs')), matching: find.byType(Scrollable)).first;
        await t.scrollUntilVisible(find.byKey(Key('done-$c')), 60, scrollable: list);
        await settle(t);
        await t.tap(find.byKey(Key('done-$c')));
        await settle(t, 200);
        expect(p.done, contains(c));
        await t.tap(find.byKey(Key('need-$c')));
        await settle(t, 300);
        await t.scrollUntilVisible(find.byKey(const Key('pdf')), 100, scrollable: list);
        await settle(t);
        await goBack(t);
        await settle(t);

        await t.drag(find.byType(Scrollable).first, const Offset(0, 4000));
        await settle(t);
        await tapOn(t, 'word');
        await settle(t);
        await t.enterText(find.byKey(const Key('word-input')), lang == 'ar' ? 'نور' : (lang == 'ja' ? 'さくら' : 'Emma'));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
        await settle(t);
        expect(find.byKey(const Key('word-view')), findsOneWidget);
        await t.scrollUntilVisible(find.byKey(const Key('word-make')), 100, scrollable: find.byType(Scrollable).first);
        await settle(t);
        await t.tap(find.byKey(const Key('word-make')));
        await settle(t);
        final word = box.mine.first;
        expect(word.total, greaterThan(60));
        expect(word.counts.length, 2);
        await t.tap(find.byKey(const Key('more')));
        await settle(t);
        await t.tap(find.text(words[lang]!['delete']!).last);
        await settle(t);
        await t.tap(find.byKey(const Key('delete-yes')));
        await settle(t);
        expect(box.mine.length, 2);
        await t.pumpWidget(const SizedBox());
        await settle(t, 300);
      });
    }
  }
}
