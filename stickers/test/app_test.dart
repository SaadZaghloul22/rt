import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stickers/data/designs.dart';
import 'package:stickers/data/packs.dart';
import 'package:stickers/main.dart';

List<StickerPack> load() => [
      for (final p in (jsonDecode(File('assets/stickers/packs.json').readAsStringSync()) as List<dynamic>).cast<Map<String, dynamic>>())
        StickerPack(p['id'] as String, p['name'] as String,
            [for (final s in (p['stickers'] as List<dynamic>).cast<Map<String, dynamic>>()) 'assets/stickers/${p['id']}/${s['file']}']),
    ];

Future<void> settle(WidgetTester t, [int steps = 7]) async {
  for (var i = 0; i < steps; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Width and height from a WebP header (VP8, VP8L or VP8X).
(int, int) webpSize(Uint8List b) {
  final d = ByteData.sublistView(b);
  final kind = String.fromCharCodes(b.sublist(12, 16));
  if (kind == 'VP8X') return (1 + (b[24] | b[25] << 8 | b[26] << 16), 1 + (b[27] | b[28] << 8 | b[29] << 16));
  if (kind == 'VP8L') {
    final v = d.getUint32(21, Endian.little);
    return ((v & 0x3FFF) + 1, ((v >> 14) & 0x3FFF) + 1);
  }
  return (d.getUint16(26, Endian.little) & 0x3FFF, d.getUint16(28, Endian.little) & 0x3FFF);
}

void main() {
  const channel = MethodChannel('stickers');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final cairo = FontLoader('Cairo');
    for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
    }
    await cairo.load();
  });

  test("the packs meet WhatsApp's limits", () {
    final raw = (jsonDecode(File('assets/stickers/packs.json').readAsStringSync()) as List<dynamic>).cast<Map<String, dynamic>>();
    expect(raw.map((p) => p['id']).toSet().length, raw.length);
    for (final p in raw) {
      final list = (p['stickers'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(list.length, inInclusiveRange(3, 30));
      expect((p['name'] as String).length, lessThan(128));
      final tray = File('assets/stickers/${p['id']}/tray.png').readAsBytesSync();
      expect(tray.length, lessThan(50 * 1024));
      expect(ByteData.sublistView(tray).getUint32(16), 96);
      for (final s in list) {
        final bytes = File('assets/stickers/${p['id']}/${s['file']}').readAsBytesSync();
        expect(bytes.length, lessThan(100 * 1024), reason: '${p['id']}/${s['file']}');
        expect(webpSize(bytes), (512, 512), reason: '${p['id']}/${s['file']}');
        expect((s['emojis'] as List<dynamic>).length, inInclusiveRange(1, 3));
      }
    }
  });

  testWidgets('a name fills every design without failing, short or long', (t) async {
    for (final name in ['نور', 'عبد الرحمن', 'Mohamed', 'أبو عبد العزيز١']) {
      for (final d in designs) {
        await t.runAsync(() async {
          final png = await d.png(name);
          expect(ByteData.sublistView(png).getUint32(16), 512);
        });
        expect(d.emojis.length, inInclusiveRange(1, 3));
      }
    }
    expect(designs.length, 12);
  });

  for (final (label, size) in [('phone', const Size(412, 860)), ('small phone', const Size(320, 540))]) {
    testWidgets('browse, add and make a name pack on a $label', (t) async {
      SharedPreferences.setMockInitialValues({});
      final calls = <String>[];
      var added = <String>{};
      final custom = <Map<String, Object>>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'targets':
            return ['com.whatsapp'];
          case 'added':
            return added.contains(call.arguments) ? ['com.whatsapp'] : <String>[];
          case 'add':
            added = {...added, (call.arguments as Map<dynamic, dynamic>)['id'] as String};
            return 'added';
          case 'custom':
            return custom;
          case 'save':
            final a = call.arguments as Map<dynamic, dynamic>;
            expect((a['images'] as List<dynamic>).length, 12);
            custom.add({'id': a['id'] as String, 'name': a['name'] as String, 'files': ['/none/01.webp', '/none/02.webp', '/none/03.webp']});
            return true;
          case 'delete':
            custom.removeWhere((p) => p['id'] == call.arguments);
            return true;
        }
        return null;
      });
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(StickersApp(packs: load(), bridge: StickerBridge(), checkUpdates: false));
      await settle(t);

      Future<void> tapKey(String key) async {
        final f = find.byKey(Key(key));
        if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 120, scrollable: find.byType(Scrollable).first);
        await t.ensureVisible(f);
        await t.pump();
        await t.tap(f);
        await settle(t);
      }

      await tapKey('add-shay');
      expect(added, {'shay'});
      expect(find.text('مضافة في واتساب'), findsOneWidget);
      await settle(t, 50);

      await tapKey('pack-jamal');
      await tapKey('sticker-0');
      expect(find.byKey(const Key('share-one')), findsOneWidget);
      await t.binding.handlePopRoute();
      await settle(t);
      await tapKey('add');
      expect(added, {'shay', 'jamal'});
      await settle(t, 50);
      await t.binding.handlePopRoute();
      await settle(t);

      await t.scrollUntilVisible(find.byKey(const Key('maker')), -120, scrollable: find.byType(Scrollable).first);
      await tapKey('maker');
      expect(t.widget<FilledButton>(find.byKey(const Key('make'))).onPressed, isNull);
      await t.enterText(find.byKey(const Key('name')), 'سعد');
      await settle(t);
      await t.runAsync(() async {
        await t.tap(find.byKey(const Key('make')));
        for (var i = 0; i < 100 && !calls.contains('save'); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await settle(t, 12);
      expect(calls, contains('save'));
      expect(find.text('ملصقات سعد'), findsOneWidget);
      await tapKey('delete');
      await tapKey('confirm-delete');
      expect(custom, isEmpty);
      expect(find.byKey(const Key('maker')), findsOneWidget);
    });
  }
}
