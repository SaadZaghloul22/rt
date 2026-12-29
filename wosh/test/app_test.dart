import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wosh/bridge.dart';
import 'package:wosh/page_server.dart';

void main() {
  test('only the game files are served', () {
    expect(assetFor('/'), 'web/index.html');
    expect(assetFor('/wasm/vision_wasm_internal.wasm'), 'web/wasm/vision_wasm_internal.wasm');
    expect(assetFor('/fonts/lalezar-arabic-400-normal.woff2'), 'web/fonts/lalezar-arabic-400-normal.woff2');
    for (final bad in ['/../pubspec.yaml', '/%2e%2e/x.js', '//x.js', '/x', '/x.txt', '/a/../b.js']) {
      expect(assetFor(bad), isNull, reason: bad);
    }
    expect(typeFor('web/x.wasm'), 'application/wasm');
    expect(typeFor('web/x.mjs'), startsWith('text/javascript'));
  });

  test('every file the page asks for exists and can be served', () {
    final js = [for (final f in ['game', 'warp', 'sound', 'words', 'wood', 'detector', 'puppets']) File('web/$f.js').readAsStringSync()].join('\n');
    final html = File('web/index.html').readAsStringSync();
    final names = <String>{
      for (final m in RegExp(r"""from\s+'\./([^']+)'|import\('\./([^']+)'\)""").allMatches(js)) m.group(1) ?? m.group(2)!,
      for (final m in RegExp(r'url\((fonts/[^)]+)\)|src="([^"]+)"').allMatches(html)) m.group(1) ?? m.group(2)!,
      'detector.js', 'face_landmarker.task', 'wasm/vision_wasm_internal.js', 'wasm/vision_wasm_internal.wasm',
    };
    for (final n in names) {
      expect(File('web/$n').existsSync(), isTrue, reason: n);
      expect(assetFor('/$n'), 'web/$n', reason: n);
    }
    expect(names.length, greaterThan(12));
  });

  test('requests from the page', () {
    final r = PageRequest.parse(jsonEncode({'share': 'x', 'file': base64Encode([1, 2, 3]), 'name': 'stone-face.webm', 'mime': 'video/webm'}))!;
    expect([r.share, r.file, r.name, r.mime], ['x', [1, 2, 3], 'stone-face.webm', 'video/webm']);
    expect(PageRequest.parse('{"camera":1}')!.camera, isTrue);
    expect(PageRequest.parse('{"settings":1}')!.settings, isTrue);
    expect(PageRequest.parse('{"share":"x","name":"../../a.sh"}')!.name, 'stone-face.mp4');
    expect(PageRequest.parse('nonsense'), isNull);
    expect(PageRequest.parse('[]'), isNull);
    expect(PageRequest.parse('{"file":"%%"}'), isNull);
  });

  test('pictures stay on the phone', () {
    final reader = File('web/detector.js').readAsStringSync();
    expect(reader.contains('self.fetch = (u, o) => mine(u)'), isTrue);
    expect(File('web/index.html').readAsStringSync().contains("connect-src 'self' blob: data:"), isTrue);
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest.contains('RECORD_AUDIO'), isFalse);
    expect(manifest.contains('gms.ads'), isFalse);
  });
}
