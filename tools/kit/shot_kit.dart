// Shared helpers for the store screenshots (copied into each app's test_shots/ by tools/new_app.py).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final shotKey = GlobalKey();
const shotRatio = 2.625;

Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
  }
  await cairo.load();
  await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  // Scripts the app's own font lacks: on a phone the system brings them.
  final extra = Directory('test_shots/fonts');
  if (extra.existsSync()) {
    for (final f in extra.listSync().whereType<File>().where((f) => f.path.endsWith('.ttf'))) {
      final bytes = ByteData.sublistView(f.readAsBytesSync());
      await (FontLoader(f.uri.pathSegments.last.split('.').first)..addFont(Future.value(bytes))).load();
    }
  }
}

void phone(WidgetTester t, [Size size = const Size(412, 915)]) {
  t.view.physicalSize = size * shotRatio;
  t.view.devicePixelRatio = shotRatio;
  addTearDown(t.view.reset);
}

Future<void> settle(WidgetTester t, [int ms = 800]) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<void> shot(WidgetTester t, String name) async {
  await t.runAsync(() async {
    final ro = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await ro.toImage(pixelRatio: shotRatio);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('screenshots/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

/// The arrow at the top, whatever the language (WidgetTester.pageBack only knows English).
Future<void> goBack(WidgetTester t) => t.tap(find.byType(BackButton).last);

Future<void> tapOn(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 100, scrollable: find.byType(Scrollable).first);
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
}
