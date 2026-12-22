import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/game/events.dart';
import 'package:kiosk/game/goods.dart';
import 'package:kiosk/game/kiosk.dart';
import 'package:kiosk/game/people.dart';
import 'package:kiosk/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Kiosk> game({int seed = 1, Map<String, Object> saved = const {}}) async {
  SharedPreferences.setMockInitialValues(saved);
  return Kiosk(await SharedPreferences.getInstance(), Random(seed));
}

/// Plays one step the way a careful owner would.
void playStep(Kiosk k, Random r) {
  final v = k.now!;
  switch (k.step) {
    case Turn.order:
      if (k.missing) {
        k.sorry();
        return;
      }
      for (final e in v.order.entries) {
        while ((k.tray[e.key] ?? 0) < e.value) {
          k.put(e.key);
        }
      }
      k.serve();
    case Turn.change:
      var due = k.paid - k.total;
      for (final n in notes.reversed) {
        while (due >= n) {
          k.addNote(n);
          due -= n;
        }
      }
      expect(k.givenSum, k.paid - k.total);
      k.giveChange();
    case Turn.answer:
      final can = [for (final c in k.choices) if (c.possible?.call(k) ?? true) c];
      expect(can, isNotEmpty, reason: 'nobody may be stuck at the window');
      k.answer(can[r.nextInt(can.length)]);
    case Turn.bye:
      k.tick(3);
  }
}

void playDay(Kiosk k, Random r) {
  k.start();
  for (var i = 0; k.open; i++) {
    expect(i, lessThan(600), reason: 'the day never ends');
    playStep(k, r);
    expect(k.stock.values.every((n) => n >= 0 && n <= k.capacity + 6), isTrue, reason: '${k.stock} ${k.line}');
    expect(k.rep, inInclusiveRange(0, 100));
    expect(k.money, greaterThanOrEqualTo(0));
  }
}

void shop(Kiosk k) {
  if (broke(k)) k.borrow();
  for (final u in upgrades) {
    if (k.money > u.price + 120) k.upgrade(u);
  }
  for (final target in [3, 6, 10]) {
    for (final g in k.openGoods) {
      while (k.have(g.id) < target && k.money > 20 && k.buy(g.id)) {}
    }
  }
}

Future<void> settle(WidgetTester t, [int steps = 7]) async {
  for (var i = 0; i < steps; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tapKey(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  for (var i = 0; i < 25 && f.hitTestable().evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).last, const Offset(0, -90));
    await settle(t, 3);
  }
  await t.tap(f);
  await settle(t, 4);
}

void screen(WidgetTester t, Size size, double text) {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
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

  test('goods, people and pictures fit together', () {
    for (final g in goods) {
      expect(g.sell % 5, 0, reason: g.id);
      expect(g.sell, greaterThan(g.buy), reason: g.id);
      expect(File(g.picture).existsSync(), isTrue, reason: g.id);
      expect(g.needs == null || upgrades.any((u) => u.id == g.needs), isTrue, reason: g.id);
    }
    for (final p in people) {
      for (final mood in ['ok', 'happy', 'angry']) {
        expect(File(p.picture(mood)).existsSync(), isTrue, reason: p.id);
      }
      expect(p.likes.every(goodById.containsKey), isTrue, reason: p.id);
      expect(p.asks.every((a) => a.contains('{x}')), isTrue, reason: p.id);
      expect(p.bargain.every((a) => a.contains('{y}') && a.contains('{t}') || a.contains('{y}')), isTrue, reason: p.id);
      expect(p.haggles == 0 || p.bargain.isNotEmpty, isTrue, reason: p.id);
      expect(p.owes == 0 || p.later.isNotEmpty, isTrue, reason: p.id);
      expect(p.happy, isNotEmpty);
      expect(p.angry, isNotEmpty);
    }
    for (final f in forecasts) {
      expect(f.wanted.every(goodById.containsKey), isTrue, reason: f.id);
    }
  });

  test('orders read like speech', () {
    expect(Kiosk.orderText({'chips': 1}), 'شيبس');
    expect(Kiosk.orderText({'chips': 2, 'cola': 1}), 'اتنين شيبس وساقع');
    expect(Kiosk.orderText({'chips': 1, 'cola': 3, 'gum': 1}), 'شيبس، تلاتة ساقع ولبان');
  });

  test('twenty owners run the kiosk for thirty days', () async {
    var allUpgrades = 0;
    for (var seed = 0; seed < 20; seed++) {
      final k = await game(seed: seed), r = Random(seed);
      for (var d = 1; d <= 30; d++) {
        expect(k.day, d);
        shop(k);
        playDay(k, r);
      }
      expect(k.lifetime, greaterThan(1500), reason: 'seed $seed');
      if (k.owned.length == upgrades.length) allUpgrades++;
      // ignore: avoid_print
      print('seed $seed: sold ${k.lifetime}, drawer ${k.money}, stars ${k.stars}, upgrades ${k.owned.length}, debts ${k.debts.length}, best day ${k.bestDay}');
      final again = Kiosk(k.prefs);
      expect((again.day, again.money, again.rep, again.lifetime, again.debts.length), (k.day, k.money, k.rep, k.lifetime, k.debts.length));
      expect(again.stock, k.stock);
    }
    // The last upgrade should be a real goal, but one that can be reached.
    expect(allUpgrades, inInclusiveRange(3, 20));
  });

  test('money adds up over a day', () async {
    final k = await game(seed: 5);
    for (var d = 0; d < 12; d++) {
      shop(k);
      final before = k.money, worth = stockValue(k), gifts = k.log.tips;
      expect(gifts, isNotNull);
      playDay(k, Random(d));
      final l = k.log;
      // Happenings may also buy or spoil goods, so compare only what the till explains.
      expect(k.money - before - l.sales - l.tips - l.repaid + l.mistakes, inInclusiveRange(-60, 0), reason: 'day $d');
      expect(worth - stockValue(k), lessThanOrEqualTo(l.cost + 80), reason: 'day $d');
    }
  });

  test('every happening has an answer that is always possible, and says something', () async {
    final k = await game(seed: 2);
    k.owned.addAll(['fridge', 'shelf', 'freezer']);
    k.day = 9;
    final seen = <String>{};
    for (var i = 0; i < 400; i++) {
      k.money = i.isEven ? 0 : 500;
      k.stock.addAll({'biscuit': 4, 'notebook': 4, 'cola': 5, 'juice': 5, 'icecream': 3});
      final h = drawHappening(k, Random(i))!;
      seen.add(h.who + h.text.substring(0, 6));
      expect(File('assets/art/${h.who}_ok.png').existsSync(), isTrue, reason: h.who);
      final can = h.choices.where((c) => c.possible?.call(k) ?? true).toList();
      expect(can, isNotEmpty, reason: h.text);
      for (final c in can.where((c) => c.possible?.call(k) ?? true)) {
        final (words, face) = c.act(k);
        expect(words, isNotEmpty);
        expect(['ok', 'happy', 'angry'], contains(face));
      }
    }
    expect(seen.length, 9);
  });

  test('wrong goods, short change and too much change', () async {
    final k = await game();
    k.start();
    k.put('gum');
    k.serve();
    expect(k.step, Turn.order);
    expect(k.line, contains('بسكوت'));
    k.take('gum');
    k.put('biscuit');
    k.serve();
    expect(k.step, Turn.bye);
    k.tick(3);
    expect(k.now!.who.id, 'hamada');
    k.put('chips');
    k.put('lolly');
    k.serve();
    expect((k.step, k.total, k.paid), (Turn.change, 15, 20));
    k.giveChange();
    expect(k.line, 'والباقي فين يا ريس؟');
    k.addNote(10);
    k.dropNote(0);
    k.addNote(5);
    final money = k.money;
    k.giveChange();
    expect(k.money, money + 15);
  });

  test('a customer who waits too long goes', () async {
    final k = await game(seed: 3);
    k.day = 4;
    k.start();
    while (k.step != Turn.order) {
      playStep(k, Random(1));
    }
    final rep = k.rep;
    for (var i = 0; i < 2000 && k.step == Turn.order; i++) {
      k.tick(.1);
    }
    expect(k.step, Turn.bye);
    expect(k.rep, lessThan(rep));
    expect(k.log.lost, greaterThan(0));
  });

  test('a day left in the middle starts again', () async {
    final k = await game(seed: 4);
    final money = k.money;
    k.start();
    playStep(k, Random(1));
    k.abandon();
    expect((k.day, k.money, k.open), (1, money, false));
    expect(k.have('biscuit'), 5);
  });

  test('a broken save starts fresh instead of crashing', () async {
    final k = await game(saved: {'kiosk': '{"day":3,"money":"x"}'});
    expect(k.stock, isNotEmpty);
    final odd = await game(saved: {
      'kiosk': jsonEncode({'day': 3, 'money': 50, 'rep': 40, 'lifetime': 9, 'bestDay': 9, 'forecast': 'gone', 'owned': ['nope'], 'stock': {'nope': 2, 'gum': 1}, 'debts': [{'who': 'nope', 'amount': 5, 'day': 1}]}),
    });
    expect((odd.day, odd.owned.length, odd.debts.length, odd.forecast.id), (3, 0, 0, 'plain'));
  });

  testWidgets('day one by hand', (t) async {
    screen(t, const Size(360, 640), 1);
    final k = await game();
    await t.pumpWidget(KioskApp(kiosk: k, checkUpdates: false));
    await settle(t);
    await tapKey(t, 'more-gum');
    expect(k.have('gum'), 6);
    await tapKey(t, 'open');
    expect(find.byKey(const Key('hint')), findsOneWidget);
    await tapKey(t, 'good-biscuit');
    await tapKey(t, 'serve');
    await settle(t, 22);
    await tapKey(t, 'good-chips');
    await tapKey(t, 'good-lolly');
    await tapKey(t, 'serve');
    await tapKey(t, 'note-5');
    await tapKey(t, 'give');
    await settle(t, 22);
    await tapKey(t, 'good-biscuit');
    await tapKey(t, 'good-biscuit');
    await tapKey(t, 'good-water');
    await tapKey(t, 'serve');
    expect(k.step, Turn.answer);
    await tapKey(t, 'answer-0');
    await settle(t, 22);
    await tapKey(t, 'good-seeds');
    await tapKey(t, 'serve');
    await tapKey(t, 'answer-0');
    expect(k.debts.single.who, 'sayed');
    await settle(t, 22);
    for (var i = 0; i < 200 && k.open; i++) {
      playStep(k, Random(i));
      await settle(t, 2);
    }
    expect(find.byKey(const Key('report')), findsOneWidget);
    await tapKey(t, 'done');
    await settle(t);
    expect(find.textContaining('يوم 2'), findsWidgets);
    await tapKey(t, 'tab-2');
    await tapKey(t, 'remind-sayed');
    expect(k.debts.first.reminded, isTrue);
    await tapKey(t, 'forgive-sayed');
    expect(k.debts.where((d) => d.who == 'sayed'), isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  for (final text in [1.0, 1.35]) {
    testWidgets('nothing overflows on a small phone, text x$text', (t) async {
      screen(t, const Size(320, 540), text);
      final k = await game(seed: 7);
      k.money = 5000;
      k.owned.addAll(upgrades.map((u) => u.id).take(8));
      for (final g in k.openGoods) {
        k.stock[g.id] = 12;
      }
      k.day = 8;
      k.debts.addAll([Debt('hassan', 45, 3), Debt('toto', 120, 2)]);
      k.save();
      await t.pumpWidget(KioskApp(kiosk: k, checkUpdates: false));
      await settle(t);
      for (final tab in ['tab-1', 'tab-2', 'tab-0']) {
        await tapKey(t, tab);
        await t.drag(find.byType(Scrollable).last, const Offset(0, -2500));
        await settle(t);
        await t.drag(find.byType(Scrollable).last, const Offset(0, 4000));
        await settle(t);
      }
      for (var day = 0; day < 3; day++) {
        await tapKey(t, 'open');
        for (var i = 0; i < 300 && k.open; i++) {
          playStep(k, Random(day * 1000 + i));
          await settle(t, 1);
        }
        await settle(t);
        await tapKey(t, 'done');
        await settle(t);
        for (final g in k.openGoods) {
          k.buy(g.id, 12);
        }
      }
      await tapKey(t, 'open');
      await tapKey(t, 'leave');
      await tapKey(t, 'leave-yes');
      expect(k.open, isFalse);
      await settle(t);
      await tapKey(t, 'settings');
      await settle(t);
      await t.pumpWidget(const SizedBox());
    });
  }
}
