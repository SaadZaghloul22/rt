// ignore_for_file: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haircut/data/shapes.dart';
import 'package:haircut/data/state.dart';
import 'package:haircut/data/styles.dart';
import 'package:haircut/main.dart';
import 'package:haircut/services/face_reader.dart';
import 'package:haircut/widgets/portrait.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_kit.dart';

class NoReader implements FaceReader {
  @override
  Future<FaceFound> read(String path, Size photo) async => const FaceFound(FaceLines.middle, detected: false);
}

void main() {
  testWidgets('screenshots', (t) async {
    await loadFonts();
    debugDisableShadows = false;
    phone(t, const Size(412, 860));

    // A contact sheet of every drawing, for checking them by eye.
    final all = [for (final s in stylesById.values) s];
    await t.pumpWidget(RepaintBoundary(
      key: shotKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Material(
          color: const Color(0xFFDCE6EE),
          child: GridView.count(crossAxisCount: 6, childAspectRatio: .62, children: [
            for (final (i, s) in all.indexed)
              CustomPaint(
                painter: Portrait(
                  FaceShape.values[i % 7],
                  Person(woman: womenHair.contains(s) || s.kind == Kind.scarf, skin: i % 4, hair: i % 5),
                  hair: s.kind == Kind.hair ? s.id : (s.kind == Kind.scarf ? null : 'sidepart'),
                  beard: s.kind == Kind.beard ? s.id : null,
                  scarf: s.kind == Kind.scarf ? s.id : null,
                  glasses: s.kind == Kind.glasses ? s.id : null,
                ),
              ),
          ]),
        ),
      ),
    ));
    await settle(t);
    await shot(t, '00_sheet');

    SharedPreferences.setMockInitialValues({'shape': 'oval'});
    final look = LookState(await SharedPreferences.getInstance());
    await t.pumpWidget(RepaintBoundary(key: shotKey, child: HaircutApp(look: look, reader: NoReader(), checkUpdates: false)));
    await settle(t);
    await shot(t, '01_home');
    look.edit(woman: true, hair: 1, skin: 0);
    await settle(t);
    await shot(t, '02_home_women');
    look.edit(woman: false, hair: 0, skin: 1);
    await tapOn(t, 'shape-round');
    await settle(t);
    await shot(t, '03_men');
    await tapOn(t, 'kind-beard');
    await settle(t);
    await shot(t, '04_beard');
    await tapOn(t, 'kind-glasses');
    await settle(t);
    await shot(t, '05_glasses');
    look.edit(woman: true, hair: 1, skin: 0);
    await tapOn(t, 'kind-hair');
    await settle(t);
    await shot(t, '06_women');
    await tapOn(t, 'kind-scarf');
    await settle(t);
    await shot(t, '07_scarf');
    look.edit(woman: false, hair: 0, skin: 1);
    await tapOn(t, 'kind-hair');
    await settle(t);
    await tapOn(t, 'style-quiff');
    await settle(t);
    await shot(t, '08_detail');
    await t.pumpWidget(const SizedBox());
    await settle(t, 300);
    debugDisableShadows = true;
  });
}
