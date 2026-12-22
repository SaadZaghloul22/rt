import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:stickers/main.dart' as app;

/// On the emulator: make a name pack for real, then read every pack through the provider as WhatsApp does.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('stickers');

  Future<void> settle(WidgetTester t, [int ms = 1200]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('the provider serves valid packs', (t) async {
    app.main();
    await settle(t, 4000);
    await binding.convertFlutterSurfaceToImage();
    await settle(t, 500);
    await binding.takeScreenshot('01_home');

    final before = await channel.invokeMapMethod<String, Object?>('check');
    expect(before!['problems'], isEmpty);
    expect(before['packs'], 6);
    expect(before['stickers'], 78);

    await t.tap(find.byKey(const Key('maker')));
    await settle(t);
    await t.enterText(find.byKey(const Key('name')), 'عبد الرحمن');
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(t);
    await binding.takeScreenshot('02_maker');
    await t.tap(find.byKey(const Key('make')));
    for (var i = 0; i < 60 && find.byKey(const Key('delete')).evaluate().isEmpty; i++) {
      await settle(t, 500);
    }
    await settle(t);
    await binding.takeScreenshot('03_made');

    final after = await channel.invokeMapMethod<String, Object?>('check');
    expect(after!['problems'], isEmpty);
    expect(after['packs'], 7);
    expect(after['stickers'], 90);

    // No WhatsApp on the emulator: the button must say so instead of failing.
    await t.tap(find.byKey(const Key('add')));
    await settle(t);
    expect(find.textContaining('واتساب مش موجود'), findsOneWidget);
    await binding.takeScreenshot('04_no_whatsapp');
  });
}
