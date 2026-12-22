// ignore_for_file: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/game/events.dart';
import 'package:kiosk/game/goods.dart';
import 'package:kiosk/game/kiosk.dart';
import 'package:kiosk/game/people.dart';
import 'package:kiosk/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_kit.dart';

void main() {
  testWidgets('screenshots', (t) async {
    await loadFonts();
    debugDisableShadows = false;
    phone(t, const Size(412, 860));
    SharedPreferences.setMockInitialValues({});
    final k = Kiosk(await SharedPreferences.getInstance(), Random(11));
    k.money = 640;
    k.rep = 78;
    k.lifetime = 1900;
    k.day = 12;
    k.forecastId = 'match';
    k.owned.addAll(['fridge', 'shelf', 'radio', 'sign', 'cards']);
    k.stock.addAll({'gum': 7, 'lolly': 6, 'biscuit': 9, 'chips': 10, 'water': 4, 'seeds': 2, 'cola': 8, 'juice': 5, 'choco': 4, 'tissue': 6, 'notebook': 3, 'battery': 5, 'card': 4});
    k.debts.addAll([Debt('hassan', 45, 9), Debt('toto', 120, 3), Debt('sayed', 30, 11, reminded: true)]);
    k.save();
    await t.pumpWidget(RepaintBoundary(key: shotKey, child: KioskApp(kiosk: k, checkUpdates: false)));
    Future<void> pictures() async {
      await t.runAsync(() async {
        final c = shotKey.currentContext!;
        for (final p in people) {
          for (final m in ['ok', 'happy', 'angry']) {
            await precacheImage(AssetImage(p.picture(m)), c);
          }
        }
        for (final m in ['ok', 'happy', 'angry']) {
          await precacheImage(AssetImage('assets/art/seller_$m.png'), c);
        }
        for (final g in goods) {
          await precacheImage(AssetImage(g.picture), c);
        }
        await precacheImage(const AssetImage('assets/art/street.png'), c);
      });
      await settle(t);
    }

    await pictures();
    await shot(t, '01_evening');
    await tapOn(t, 'tab-1');
    await settle(t);
    await shot(t, '02_upgrades');
    await tapOn(t, 'tab-2');
    await settle(t);
    await shot(t, '03_notebook');
    await tapOn(t, 'open');
    await settle(t);

    Future<void> meet(Visit v, {double late = .1}) async {
      k.queue.insert(0, v);
      k.step = Turn.bye;
      k.hurry();
      k.visits = 12;
      await settle(t, 200);
      k.gone = (late * 12).round();
      await settle(t, 600);
    }

    await meet(Visit(personById['hassan']!, Kind.haggle, order: {'juice': 2, 'biscuit': 3}));
    k.put('juice');
    k.put('juice');
    k.put('biscuit');
    await settle(t);
    await shot(t, '04_order');
    k.put('biscuit');
    k.put('biscuit');
    k.serve();
    await settle(t);
    await shot(t, '05_haggle');
    k.answer(k.choices.first);
    await settle(t, 400);
    await shot(t, '06_happy');
    await meet(Visit(personById['fawzy']!, Kind.plain, order: {'cola': 1, 'seeds': 1}), late: .4);
    k.put('cola');
    k.put('seeds');
    k.serve();
    if (k.step != Turn.change) {
      await meet(Visit(personById['medhat']!, Kind.plain, order: {'card': 1, 'cola': 1}), late: .4);
      k.put('card');
      k.put('cola');
      k.serve();
    }
    var due = k.paid - k.total;
    for (final n in notes.reversed) {
      while (due >= n) {
        k.addNote(n);
        due -= n;
      }
    }
    await settle(t);
    await shot(t, '07_change');
    await meet(Visit(personById['toto']!, Kind.later, order: {'chips': 2, 'cola': 1}), late: .6);
    k.put('chips');
    k.put('chips');
    k.put('cola');
    k.serve();
    await settle(t);
    await shot(t, '08_later');
    await meet(Visit(personById['hamada']!, Kind.short, order: {'chips': 1}, amount: 7), late: .7);
    k.put('chips');
    k.serve();
    await settle(t);
    await shot(t, '09_child');
    final talk = Happening('salma', 'عمو، القطة دي جعانة خالص.. ممكن تاكل حاجة؟', [
      Choice('خدي لها بسكوتة', (k) => ('بصّ! بتحبك!', 'happy')),
      Choice('مش دلوقتي', (k) => ('حاضر.', 'ok')),
    ]);
    await meet(Visit(personById['salma']!, Kind.talk, talk: talk), late: .8);
    await shot(t, '10_talk');
    await meet(Visit(personById['karim']!, Kind.plain, order: {'gum': 1, 'tissue': 1, 'choco': 1}), late: .9);
    await shot(t, '11_groom');
    k.put('water');
    k.serve();
    await settle(t);
    await shot(t, '12_wrong');
    k.queue.clear();
    k.log
      ..sales = 385
      ..cost = 251
      ..tips = 25
      ..served = 13
      ..lost = 1
      ..repBefore = 71;
    k.step = Turn.bye;
    k.hurry();
    await settle(t, 600);
    await shot(t, '13_report');
    await t.pumpWidget(const SizedBox());
    await settle(t, 300);
    debugDisableShadows = true;
  });
}
