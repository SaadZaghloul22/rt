// ignore_for_file: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remote/data/brands.dart';
import 'package:remote/ir/codes.dart';
import 'package:remote/ir/ir.dart';
import 'package:remote/main.dart';
import 'package:remote/store/remotes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_kit.dart';

SavedRemote saved(Kind kind, String brand, String code, String name, String id, {AcState ac = const AcState()}) =>
    SavedRemote(id: id, kind: kind, brand: brand, name: name, code: code, ac: ac);

void main() {
  testWidgets('screenshots', (t) async {
    await loadFonts();
    debugDisableShadows = false;
    phone(t, const Size(412, 860));
    List<int> open(String f) => gzip.decode(File('assets/data/$f').readAsBytesSync());
    final codes = Codes.parse(Uint8List.fromList(open('signals.gz')), jsonDecode(utf8.decode(open('codes.gz'))) as Map<String, dynamic>);
    final all = [
      saved(Kind.ac, 'Carrier', 'ac:COOLIX', 'مكيف أوضة النوم', '1', ac: const AcState(on: true, temp: 23, fan: 2)),
      saved(Kind.tv, 'Samsung', 'tv:Samsung:0', 'تلفزيون الصالة', '2'),
      saved(Kind.ac, 'Sharp', 'ac:SHARP_AC_1', 'مكيف الصالة', '3'),
      saved(Kind.fan, 'Honeywell', 'fan:Honeywell:0', 'مروحة المكتب', '4'),
    ];
    Future<Remotes> open_(List<SavedRemote> list) async {
      SharedPreferences.setMockInitialValues({'remotes': jsonEncode([for (final r in list) r.toJson()])});
      final remotes = Remotes(await SharedPreferences.getInstance(), codes);
      await t.pumpWidget(RepaintBoundary(key: shotKey, child: RemoteApp(key: UniqueKey(), remotes: remotes, checkUpdates: false)));
      await settle(t);
      return remotes;
    }

    await open_(all);
    await shot(t, '01_home');
    for (final (i, n) in const ['1', '2', '3', '4'].indexed) {
      await tapOn(t, 'remote-$n');
      await settle(t);
      await shot(t, '0${i + 2}_remote$n');
      if (n == '2') {
        await t.tap(find.byKey(const Key('key-power')));
        await settle(t, 150);
        await shot(t, '06_tv_sent');
        await settle(t);
        final numbers = find.byKey(const Key('numbers'));
        if (numbers.evaluate().isNotEmpty) {
          await tapOn(t, 'numbers');
          await settle(t);
          await t.drag(find.byType(Scrollable).last, const Offset(0, -500));
          await settle(t);
          await shot(t, '07_tv_numbers');
        }
      }
      await t.binding.handlePopRoute();
      await settle(t);
    }
    await open_(const []);
    await shot(t, '08_empty');
    await tapOn(t, 'kind-ac');
    await settle(t);
    await shot(t, '09_brands');
    await tapOn(t, 'brand-Gree');
    await settle(t);
    await shot(t, '10_pair');
    await tapOn(t, 'try');
    await settle(t);
    await shot(t, '11_asked');
    Ir.available.value = false;
    await open_(const []);
    await shot(t, '12_no_ir');
    Ir.available.value = true;
    await t.pumpWidget(const SizedBox());
    await settle(t, 300);
    debugDisableShadows = true;
  });
}
