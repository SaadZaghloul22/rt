// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mawarith/engine/heirs.dart';
import 'package:mawarith/engine/solver.dart';
import 'package:mawarith/main.dart';
import 'package:mawarith/screens/land_screen.dart';
import 'package:mawarith/screens/result_screen.dart';
import 'package:mawarith/services/report.dart';
import 'package:mawarith/services/store_prompts.dart';
import 'package:mawarith/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
  }
  await cairo.load();
  await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  const emoji = '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf';
  if (File(emoji).existsSync()) {
    await (FontLoader('NotoColorEmoji')..addFont(Future.value(ByteData.sublistView(File(emoji).readAsBytesSync())))).load();
  }
}

void main() {
  const size = Size(412, 915);
  const ratio = 2.625;
  final shotKey = GlobalKey();

  Future<void> settle(WidgetTester t, [int ms = 800]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t, 500);
    await t.runAsync(() async {
      final ro = shotKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: ratio);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('screenshots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('screenshots', (tester) async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await loadFonts();
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);

    final family = {Heir.wife: 1, Heir.son: 2, Heir.daughter: 1, Heir.mother: 1};
    final saved = [
      SavedCase(at: DateTime(2026, 11, 20), school: School.saudi, gender: Gender.male, counts: family, estate: const Estate(total: 900000, debts: 20000)),
      SavedCase(at: DateTime(2026, 11, 2), school: School.egypt, gender: Gender.female, counts: const {Heir.husband: 1, Heir.mother: 1, Heir.matBrother: 2, Heir.fullBrother: 1}, estate: const Estate(total: 1200000)),
      SavedCase(at: DateTime(2026, 10, 14), school: School.saudi, gender: Gender.male, counts: const {Heir.wife: 2, Heir.daughter: 3, Heir.fullBrother: 2}, estate: const Estate()),
    ];

    for (final lang in ['ar', 'en']) {
      SharedPreferences.setMockInitialValues({
        'lang': lang,
        'theme': 1,
        'school': 'saudi',
        'gender': 'male',
        'counts': jsonEncode({for (final e in family.entries) e.key.name: e.value}),
        'estate': jsonEncode(const Estate(total: 900000, funeral: 5000, debts: 20000).toJson()),
        'saved': [for (final s in saved) jsonEncode(s.toJson())],
      });
      final app = AppState(await SharedPreferences.getInstance());
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: MawarithRoot(app: app, checkUpdates: false)));
      await settle(tester);
      final p = lang == 'ar' ? '' : 'en_';
      await shot(tester, '${p}01_heirs');

      final list = find.descendant(of: find.byKey(const Key('calc-list')), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.byKey(const Key('add-fullSister')), 300, scrollable: list);
      await settle(tester, 300);
      await shot(tester, '${p}02_siblings');

      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      void open(School s, Gender g, Map<Heir, int> c, Estate e) =>
          nav.push(MaterialPageRoute(builder: (_) => ResultScreen(school: s, gender: g, counts: c, estate: e)));

      open(School.saudi, Gender.male, family, const Estate(total: 900000, funeral: 5000, debts: 20000));
      await settle(tester);
      await shot(tester, '${p}03_result');
      showShareSheet(tester.element(find.byKey(const Key('result-list'))), Solver.solve(family, School.saudi),
          const Estate(total: 900000, funeral: 5000, debts: 20000));
      await settle(tester);
      await shot(tester, '${p}08_share');
      nav.pop();
      await settle(tester);
      nav.pop();
      await settle(tester);

      // Land: metres in the Saudi case, feddans in the Egyptian one, and the same on paper.
      final sol = Solver.solve(family, School.saudi);
      nav.push(MaterialPageRoute(builder: (_) => LandScreen(solution: sol, estate: const Estate(total: 900000, funeral: 5000, debts: 20000))));
      await settle(tester);
      await tester.enterText(find.byKey(const Key('land-area')), '600');
      await tester.enterText(find.byKey(const Key('land-price')), '1500');
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await shot(tester, '${p}09_land');
      nav.pop();
      await settle(tester);
      final eg = Solver.solve(family, School.egypt);
      nav.push(MaterialPageRoute(builder: (_) => LandScreen(solution: eg, estate: const Estate())));
      await settle(tester);
      await tester.enterText(find.byKey(const Key('land-area')), '5');
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await shot(tester, '${p}10_feddan');
      nav.pop();
      await settle(tester);
      await tester.runAsync(() async {
        final doc = reportOf(lang, sol, const Estate(total: 900000, funeral: 5000, debts: 20000),
            land: const Land(area: 600, price: 1500), reason: (h) => basisText(lang, h), now: DateTime(2026, 12, 31));
        File('screenshots/${p}11_pdf.png').writeAsBytesSync(await doc.png(0));
        File('screenshots/${p}report.pdf').writeAsBytesSync(await doc.pdf());
      });
      StorePrompts.card.value = true;
      open(School.saudi, Gender.male, const {Heir.son: 1, Heir.daughter: 1}, const Estate(total: 300000));
      await settle(tester);
      await shot(tester, '${p}12_rate');
      StorePrompts.card.value = false;
      nav.pop();
      await settle(tester);

      open(School.egypt, Gender.female, const {Heir.husband: 1, Heir.mother: 1, Heir.matBrother: 2, Heir.fullBrother: 1}, const Estate(total: 1200000));
      await settle(tester);
      await shot(tester, '${p}04_egypt');
      nav.pop();
      await settle(tester);

      open(School.saudi, Gender.female, const {Heir.husband: 1, Heir.fullSister: 2, Heir.mother: 1}, const Estate(total: 300000));
      await settle(tester);
      await shot(tester, '${p}05_awl');
      nav.pop();
      await settle(tester);

      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      shell.go(1);
      await settle(tester);
      await shot(tester, '${p}06_saved');
      shell.go(2);
      await settle(tester);
      await shot(tester, '${p}07_learn');
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }
  });
}
