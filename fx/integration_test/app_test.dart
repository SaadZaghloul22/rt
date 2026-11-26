import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fx_convert/main.dart' as app;
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester t, [int ms = 1000]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('live rates, convert, pick currency', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setString('lang', 'ar');
    app.main();
    for (var i = 0; i < 30 && find.textContaining('آخر تحديث').evaluate().isEmpty; i++) {
      await settle(tester);
    }
    await binding.convertFlutterSurfaceToImage();
    expect(find.textContaining('آخر تحديث'), findsOneWidget);
    await binding.takeScreenshot('01_live');
    await tester.enterText(find.byKey(const Key('amount')), '500');
    await settle(tester);
    await tester.tap(find.byKey(const Key('to')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('cur-search')), 'INR');
    await settle(tester);
    await tester.tap(find.byKey(const Key('cur-INR')));
    await settle(tester);
    expect(find.textContaining('INR', findRichText: true), findsWidgets);
    await binding.takeScreenshot('02_inr');
  });
}
