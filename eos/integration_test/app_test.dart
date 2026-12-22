import 'package:eos_calc/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// On the emulator: real date picker, typing, calculating, saving, switching language.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester t, [int ms = 1000]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('calculate through the UI', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setString('lang', 'ar');
    await prefs.setString('country', 'sa');
    app.main();
    await settle(tester, 2500);
    await binding.convertFlutterSurfaceToImage();

    // start date through the real picker (opens three years back; confirm it)
    await tester.tap(find.byKey(const Key('start')));
    await settle(tester);
    await binding.takeScreenshot('00_picker');
    await tester.tap(find.byType(TextButton).last);
    await settle(tester);

    await tester.enterText(find.byKey(const Key('wage')), '12500');
    await settle(tester, 500);
    // The keyboard covers the button until it is closed.
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    await tester.ensureVisible(find.byKey(const Key('calculate')));
    await settle(tester, 500);
    await tester.tap(find.byKey(const Key('calculate')));
    await settle(tester, 1500);
    expect(find.byKey(const Key('result-total')), findsOneWidget);
    await binding.takeScreenshot('01_result');

    await tester.ensureVisible(find.byKey(const Key('save')));
    await tester.tap(find.byKey(const Key('save')));
    await settle(tester);
    await tester.tap(find.text('السجل'));
    await settle(tester);
    expect(find.textContaining('12,500').evaluate().isEmpty, isTrue); // history shows totals, not wage
    await binding.takeScreenshot('02_history');

    await tester.tap(find.text('الحاسبة'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('lang')));
    await settle(tester);
    expect(find.text('End of Service Calculator'), findsWidgets);
    await binding.takeScreenshot('03_english');
  });
}
