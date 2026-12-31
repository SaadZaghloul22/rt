import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mawarith/engine/heirs.dart';
import 'package:mawarith/engine/solver.dart';
import 'package:mawarith/screens/result_screen.dart';
import 'package:mawarith/main.dart';
import 'package:mawarith/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('pick heirs, see shares, save', (tester) async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'lang': 'ar', 'school': 'saudi'});
    final app = AppState(await SharedPreferences.getInstance());
    await tester.pumpWidget(MawarithRoot(app: app, checkUpdates: false));
    await tester.pump();

    // Nothing chosen yet.
    await tester.tap(find.byKey(const Key('calc-btn')));
    await tester.pump();
    expect(find.byKey(const Key('result-list')), findsNothing);

    final list = find.descendant(of: find.byKey(const Key('calc-list')), matching: find.byType(Scrollable)).first;
    for (final k in ['add-wife', 'add-son', 'add-daughter', 'add-daughter']) {
      await tester.scrollUntilVisible(find.byKey(Key(k)), 200, scrollable: list);
      await tester.tap(find.byKey(Key(k)));
      await tester.pump();
    }
    expect(app.heirs, {Heir.wife: 1, Heir.son: 1, Heir.daughter: 2});

    await tester.tap(find.byKey(const Key('calc-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('result-list')), findsOneWidget);
    expect(find.byKey(const Key('heir-son')), findsOneWidget);
    expect(find.text('7/16'), findsNWidgets(2)); // son and the two daughters together
    expect(find.text('1/8'), findsOneWidget);

    // Land: 160 m2 split as 1/8, 7/16 and 7/16.
    await tester.scrollUntilVisible(find.byKey(const Key('open-land')), 200,
        scrollable: find.descendant(of: find.byKey(const Key('result-list')), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(find.byKey(const Key('open-land')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-land')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('land-area')), '١٦٠');
    await tester.pumpAndSettle();
    expect(find.text('20 م²'), findsOneWidget);
    expect(find.text('70 م²'), findsNWidgets(2));
    expect(find.text('3 قيراط من 24 قيراطًا'), findsOneWidget);
    expect(find.text('لكل فرد 35 م²'), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const Key('land-list')))).pop();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.byKey(const Key('save-case')), 200,
        scrollable: find.descendant(of: find.byKey(const Key('result-list')), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(find.byKey(const Key('save-case')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-case')));
    await tester.pump();
    expect(app.saved.length, 1);

    // Share sheet shows the picture card.
    showShareSheet(tester.element(find.byKey(const Key('result-list'))), Solver.solve(app.heirs, School.saudi), const Estate(total: 1000));
    await tester.pumpAndSettle();
    expect(find.byType(ShareCard), findsOneWidget);
    expect(find.byKey(const Key('share-image')), findsOneWidget);
    expect(find.byKey(const Key('share-pdf')), findsOneWidget);
    Navigator.of(tester.element(find.byType(ShareCard))).pop();
    await tester.pumpAndSettle();

    // Women can have a husband, not wives.
    app.setGender(Gender.female);
    expect(app.heirs.containsKey(Heir.wife), isFalse);

    app.setLang('en');
    await tester.pump();
    expect(find.text('Division'), findsOneWidget);
  });
}
