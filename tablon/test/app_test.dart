import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tablon/core/say.dart';
import 'package:tablon/data/cases.dart';
import 'package:tablon/data/exam.dart';
import 'package:tablon/data/lamps.dart';
import 'package:tablon/main.dart';
import 'package:tablon/sim/cluster.dart';

void run(Cluster c, double seconds) {
  for (var i = 0; i < seconds * 60; i++) {
    c.tick(1 / 60);
  }
}

Cluster started() {
  final c = Cluster()..brake = true;
  c.pressStart();
  run(c, 4);
  return c;
}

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

  test('every lamp has a picture, texts and its own id', () {
    expect(lamps.map((l) => l.id).toSet().length, lamps.length);
    expect(lamps.map((l) => l.name).toSet().length, lamps.length);
    for (final l in lamps) {
      expect(File(l.asset).existsSync(), isTrue, reason: l.id);
      expect(l.meaning.length > 10 && l.action.length > 8, isTrue, reason: l.id);
    }
    for (final f in Cluster.possibleFaults) {
      expect(lampOf(f).id, f);
    }
  });

  test('both wordings are complete, and only the Egyptian one is Egyptian', () {
    addTearDown(() => Dialect.egyptian.value = true);
    List<String> all() => [
          for (final l in lamps) ...[l.name, l.meaning, l.action],
          for (final c in lampCases) ...[c.title, c.why, c.todo],
          for (final u in Urgency.values) u.label,
        ];
    Dialect.egyptian.value = true;
    final eg = all();
    Dialect.egyptian.value = false;
    final ar = all();
    expect(ar.length, eg.length);
    final egyptian = RegExp(r'(^|[ .،:«(])(مش|إيه|بتاع|بتاعة|دي|ده|وإنت|عشان|لسه|عربية|العربية|عربيتك|أقف|دوس|مية|الموتور|كاوتش|الكاوتش|منوّرة|بتنوّر|هيبقى|متكمّلش|اكشف)([ .،:»)]|$)');
    for (final (i, t) in ar.indexed) {
      expect(egyptian.hasMatch(t), isFalse, reason: t);
      expect(t.trim(), isNotEmpty);
      expect(eg[i].trim(), isNotEmpty);
    }
    expect(lamps.map((l) => l.name).toSet().length, lamps.length);
    for (final c in lampCases) {
      expect(c.show.map(lampOf), isNotEmpty);
    }
    expect(lampCases.map((c) => c.id).toSet().length, lampCases.length);
  });

  test('phones in Egypt start in Egyptian, others in plain Arabic, and a choice is kept', () async {
    addTearDown(() => Dialect.egyptian.value = true);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    Dialect.init(prefs, country: 'EG');
    expect(Dialect.egyptian.value, isTrue);
    Dialect.init(prefs, country: 'SA');
    expect(Dialect.egyptian.value, isFalse);
    Dialect.init(prefs);
    expect(say('أ', 'ب'), 'ب');
    Dialect.set(true);
    await Future<void>.delayed(Duration.zero);
    Dialect.init(prefs, country: 'SA');
    expect(Dialect.egyptian.value, isTrue);
  });

  test('every lamp can be found by its shape, and a colour never hides all of them', () {
    final reachable = {for (final s in Shape.values) ...findLamps(shape: s).lamps.map((l) => l.id)};
    expect(reachable, {for (final l in lamps) l.id});
    for (final c in LampColor.values) {
      for (final s in Shape.values) {
        expect(findLamps(color: c, shape: s).lamps, isNotEmpty);
      }
    }
    expect(findLamps(color: LampColor.red, shape: Shape.liquid).lamps.map((l) => l.id), ['oil', 'temp']);
    final person = findLamps(color: LampColor.blue, shape: Shape.person);
    expect(person.otherColor, isTrue);
    expect(findLamps().lamps.length, lamps.length);
  });

  test('starting: needs the brake, then the self-test clears', () {
    final c = Cluster();
    expect(c.pressStart(), isNotNull);
    expect(c.power, Power.on);
    expect(c.lit, containsAll(['oil', 'battery', 'engine', 'airbag']));
    run(c, 3);
    expect(c.lit, containsAll(['oil', 'battery']));
    expect(c.lit, isNot(contains('engine')));
    c.brake = true;
    expect(c.pressStart(), isNull);
    expect(c.power, Power.cranking);
    run(c, 3);
    expect(c.running, isTrue);
    expect(c.rpm, closeTo(Cluster.idle, 40));
    expect(c.lit, {'seatbelt', 'handbrake'});
    c.dispose();
  });

  test('gear rules', () {
    final c = Cluster();
    expect(c.shift(Gear.d), isNotNull, reason: 'power is off');
    c.dispose();
    final r = started();
    r.brake = false;
    expect(r.shift(Gear.d), isNotNull, reason: 'brake first');
    expect(r.gear, Gear.p);
    r.brake = true;
    expect(r.shift(Gear.d), isNull);
    expect(r.gear, Gear.d);
    r.dispose();
  });

  test('driving: speeds up through the gears, brakes, and will not park while moving', () {
    final c = started()
      ..handbrake = false
      ..shift(Gear.d)
      ..brake = false
      ..gas = true;
    run(c, 6);
    expect(c.speed, greaterThan(70));
    expect(c.step, greaterThan(1));
    expect(c.rpm, inInclusiveRange(1000, Cluster.redline));
    run(c, 60);
    expect(c.speed, lessThanOrEqualTo(Cluster.topSpeed));
    expect(c.shift(Gear.p), isNotNull);
    expect(c.pressStart(), isNotNull, reason: 'not while moving');
    c
      ..gas = false
      ..brake = true;
    run(c, 8);
    expect(c.speed, 0);
    expect(c.shift(Gear.p), isNull);
    expect(c.pressStart(), isNull);
    expect(c.power, Power.off);
    c.dispose();
  });

  test('revving in park moves the needle but not the car', () {
    final c = started()..gas = true;
    run(c, 3);
    expect(c.rpm, greaterThan(5000));
    expect(c.speed, 0);
    c.dispose();
  });

  test('switches, blinkers, faults and fuel light their lamps', () {
    final c = started();
    c.toggleLeft();
    c.toggleRight();
    expect(c.left, isFalse);
    var on = 0, off = 0;
    for (var i = 0; i < 160; i++) {
      c.tick(.02);
      c.lit.contains('turn_right') ? on++ : off++;
    }
    expect(on, greaterThan(40));
    expect(off, greaterThan(40));
    c.set(() => c.doorOpen = true);
    expect(c.lit, contains('door'));
    final seen = <String>{};
    for (var i = 0; i < Cluster.possibleFaults.length; i++) {
      seen.add(c.breakSomething(Random(i))!);
    }
    expect(seen.length, Cluster.possibleFaults.length);
    expect(c.breakSomething(Random(1)), isNull);
    c.repair('engine');
    expect(c.lit, isNot(contains('engine')));
    c.fuel = .05;
    expect(c.lit, contains('fuel'));
    c.dispose();
  });

  test('exam questions always hold exactly one right answer', () {
    for (var seed = 0; seed < 40; seed++) {
      final e = makeExam(Random(seed));
      expect(e.length, 10);
      expect(e.map((q) => q.lamp.id).toSet().length, 10);
      for (final q in e) {
        expect(q.options.toSet().length, q.options.length);
        expect(q.options.where((o) => o == q.answer).length, 1);
        expect(q.options.length, q.askAction ? 3 : 4);
      }
    }
  });

  for (final (label, size) in [('phone', const Size(412, 860)), ('small phone', const Size(320, 540))]) {
    testWidgets('drive, read a lamp and sit the exam on a $label', (t) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(TablonApp(prefs: prefs, checkUpdates: false));
      await settle(t);

      Future<void> tapKey(String key) async {
        final f = find.byKey(Key(key));
        if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 80, scrollable: find.byType(Scrollable).first);
        await t.ensureVisible(f);
        await t.pump();
        await t.tap(f);
        await settle(t, 3);
      }

      await tapKey('brake');
      expect(find.text('ماسك'), findsOneWidget, reason: 'a quick tap holds the brake');
      await tapKey('start');
      await settle(t, 35);
      expect(find.text('STOP\nENGINE'), findsOneWidget);
      await tapKey('sw-handbrake');
      await tapKey('gear-D');
      final gas = find.byKey(const Key('gas'));
      await t.ensureVisible(gas);
      await t.pump();
      final finger = await t.startGesture(t.getCenter(gas));
      await settle(t, 40);
      await finger.up();
      await settle(t, 2);
      await tapKey('gear-P');
      expect(find.textContaining('أقف خالص'), findsOneWidget);
      await settle(t, 45);

      await tapKey('fault');
      await tapKey('panel-seatbelt');
      expect(find.text('تعمل إيه'), findsOneWidget);
      await t.binding.handlePopRoute();
      await settle(t);

      await tapKey('tab-lamps');
      await tapKey('filter-stop');
      expect(find.byKey(const Key('lamp-tpms')), findsNothing);
      await tapKey('lamp-oil');
      expect(find.textContaining('اطفي الموتور على طول'), findsOneWidget);
      await t.binding.handlePopRoute();
      await settle(t);

      await tapKey('open-finder');
      await settle(t);
      await tapKey('color-red');
      await tapKey('shape-liquid');
      await t.scrollUntilVisible(find.byKey(const Key('found-oil')), 80, scrollable: find.byType(Scrollable).first);
      expect(find.byKey(const Key('found-washer')), findsNothing);
      await t.tap(find.byKey(const Key('found-oil')));
      await settle(t);
      expect(find.text('زيت الموتور مش بيوصل بالضغط الكافي.'), findsOneWidget);
      await t.binding.handlePopRoute();
      await settle(t);
      await t.binding.handlePopRoute();
      await settle(t);
      await tapKey('open-cases');
      await settle(t);
      await tapKey('case-flicker');
      await settle(t);
      expect(find.textContaining('أصابع البطارية مرخية'), findsOneWidget);
      await t.binding.handlePopRoute();
      await settle(t);

      await tapKey('tab-exam');
      await tapKey('begin');
      for (var i = 0; i < 10; i++) {
        final id = (t.widget(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('exam-'))).key! as ValueKey<String>)
            .value
            .substring(5);
        final right = i.isOdd ? lampOf(id).urgency.label : lampOf(id).name;
        final index = [
          for (var k = 0; k < (i.isOdd ? 3 : 4); k++)
            t.widget<Text>(find.descendant(of: find.byKey(Key('opt-$k'), skipOffstage: false), matching: find.byType(Text, skipOffstage: false), skipOffstage: false)).data,
        ].indexOf(right);
        await tapKey('opt-$index');
        await tapKey('next');
      }
      expect(t.widget<Text>(find.byKey(const Key('score'))).data, '10 من 10');
      expect(prefs.getInt('best'), 10);
    });
  }
}
