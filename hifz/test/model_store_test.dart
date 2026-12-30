import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/ear/model_store.dart';

void main() {
  final r = Random(3), sizes = [5000, 5000, 3000], all = List<int>.generate(13000, (_) => r.nextInt(256)), sum = '${sha256.convert(all)}';
  late HttpServer server;
  late Directory dir;
  var cutAt = -1, ranges = true, down = false, spoil = false, hits = 0;

  setUp(() async {
    cutAt = -1;
    ranges = true;
    down = spoil = false;
    hits = 0;
    dir = await Directory.systemTemp.createTemp('store');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((q) async {
      hits++;
      final a = q.uri.pathSegments, i = int.parse(a.last.substring(a.last.length - 1));
      if (down && a.first == 'a') {
        q.response.statusCode = 502;
        return q.response.close();
      }
      var part = all.sublist(i * 5000, min(all.length, i * 5000 + sizes[i]));
      if (spoil) part = List.filled(part.length, 7);
      final range = q.headers.value('range');
      if (range != null && ranges) {
        q.response.statusCode = 206;
        part = part.sublist(int.parse(range.substring(6, range.length - 1)));
      }
      if (cutAt >= 0 && i == 1) {
        part = part.sublist(0, cutAt); // the line drops in the middle of the second part
        cutAt = -1;
      }
      q.response.add(part);
      await q.response.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await dir.delete(recursive: true);
  });

  ModelStore store() => ModelStore(dir, sources: ['http://127.0.0.1:${server.port}/a/0', 'http://127.0.0.1:${server.port}/b/0'], sizes: sizes, sum: sum);

  for (final withRanges in [true, false]) {
    test('a dropped line continues from where it stopped (ranges: $withRanges)', () async {
      ranges = withRanges;
      cutAt = 1200;
      final s = store();
      await s.look();
      expect(s.ready, isFalse);
      expect(await s.fetch(), isTrue);
      expect(s.file.readAsBytesSync(), all);
      expect(hits, 4, reason: 'parts 0, 1 (cut), 1 again, 2');
      final again = store();
      await again.look();
      expect(again.ready, isTrue);
      await again.remove();
      expect(again.ready, isFalse);
    });
  }

  test('the second source is used when the first is down', () async {
    down = true;
    expect(await store().fetch(), isTrue);
  });

  test('a spoiled file is refused', () async {
    spoil = true;
    final s = store();
    expect(await s.fetch(), isFalse);
    expect(s.problem, 'net');
    expect(s.ready, isFalse);
    spoil = false;
    expect(await s.fetch(), isTrue);
  });
}
