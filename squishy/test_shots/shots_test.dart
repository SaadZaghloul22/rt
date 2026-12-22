// ignore_for_file: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:squishy/game/shelf.dart';
import 'package:squishy/game/snacks.dart';
import 'package:squishy/main.dart';

import 'shot_kit.dart';

void main() {
  testWidgets('screenshots', (t) async {
    await loadFonts();
    debugDisableShadows = false;
    phone(t, const Size(412, 860));
    SharedPreferences.setMockInitialValues({
      'owned': [for (final s in snacks) '${s.id}:0', 'kunafa:1', 'butter:2', 'qatayef:1', 'baklava:2', 'maamoul:1'],
      'points': 58,
      'total': 412,
      'boxes': 20,
    });
    final shelf = Shelf(await SharedPreferences.getInstance(), Random(4));
    await t.pumpWidget(RepaintBoundary(key: shotKey, child: SquishyApp(shelf: shelf, checkUpdates: false)));
    await settle(t);
    await shot(t, '01_sambousa');
    final c = t.getCenter(find.byKey(const Key('squishy')));
    var n = 1;
    for (final s in snacks.skip(1)) {
      n++;
      shelf.show(Piece(s, 0));
      await settle(t);
      TestGesture? g;
      if (n.isEven) {
        g = await t.startGesture(c + const Offset(-50, 30), pointer: 20 + n);
        await settle(t, 300);
        await g.moveBy(const Offset(-45, -20));
        await settle(t, 300);
      }
      await shot(t, '${n.toString().padLeft(2, '0')}_${s.id}');
      await g?.up();
      await settle(t, 3500);
    }
    shelf.show(Piece(snacks[4], 1));
    await settle(t);
    await shot(t, '17_gold');
    shelf.show(Piece(snacks[1], 2));
    await settle(t);
    await shot(t, '18_galaxy');
    await tapOn(t, 'shelf');
    await settle(t);
    await shot(t, '19_shelf');
    await t.binding.handlePopRoute();
    await settle(t);
    await tapOn(t, 'box');
    await settle(t, 500);
    await shot(t, '20_box');
    await settle(t, 2000);
    await shot(t, '21_won');
    await t.pumpWidget(const SizedBox());
    await settle(t, 300);
    debugDisableShadows = true;
  });
}
