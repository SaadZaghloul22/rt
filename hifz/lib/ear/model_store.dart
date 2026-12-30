import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// The listening file (the speech model): downloaded once in four parts, checked, then used without internet.
class ModelStore extends ChangeNotifier {
  ModelStore(this.dir, {this.sources = _sources, this.sizes = _sizes, this.sum = _sum, HttpClient Function()? client}) : _client = client ?? HttpClient.new;

  static const _sources = [
    'https://tasmee.acc-zaghloulsaad.workers.dev/model/0',
    'https://raw.githubusercontent.com/SaadZaghloul22/rt/d336fca2685e8fbf951910d09c1c3e6506e06caf/model.part0',
  ];
  static const _sizes = [24000000, 24000000, 24000000, 16307366];
  static const _sum = '4767182cd92975869f81a7e32700b14ca2b04e8dc97a15ff220a8697f4639488';

  final Directory dir;
  final List<String> sources;
  final List<int> sizes;
  final String sum;
  final HttpClient Function() _client;

  File get file => File('${dir.path}/ear-1.onnx');
  File get _open => File('${dir.path}/ear-1.part');
  int get total => sizes.fold(0, (a, b) => a + b);

  bool ready = false, busy = false, checking = false;
  double progress = 0;

  /// 'net', 'space' or 'file'; null when all is well.
  String? problem;
  bool _stop = false;

  Future<void> look() async {
    ready = await file.exists() && await file.length() == total;
    if (!ready && await _open.exists()) progress = (await _open.length()) / total;
    notifyListeners();
  }

  void cancel() => _stop = true;

  /// Continues from the last byte that arrived. Returns true when the file is ready.
  Future<bool> fetch() async {
    if (ready) return true;
    if (busy) return false;
    busy = true;
    _stop = false;
    problem = null;
    notifyListeners();
    try {
      await dir.create(recursive: true);
      for (var turn = 0; !_stop; turn++) {
        try {
          await _download(sources[turn % sources.length]);
          break;
        } on FileSystemException catch (e) {
          problem = e.osError?.errorCode == 28 ? 'space' : 'file';
          return false;
        } catch (e) {
          debugPrint('model: $e');
          if (turn >= sources.length * 2 - 1) {
            problem = 'net';
            return false;
          }
          await Future<void>.delayed(Duration(seconds: 1 + turn));
        }
      }
      if (_stop) return false;
      checking = true;
      notifyListeners();
      final good = await compute(_check, (_open.path, sum));
      if (!good) {
        await _open.delete();
        progress = 0;
        problem = 'net';
        return false;
      }
      await _open.rename(file.path);
      ready = true;
      return true;
    } catch (e) {
      debugPrint('model: $e');
      problem ??= 'file';
      return false;
    } finally {
      busy = checking = false;
      notifyListeners();
    }
  }

  Future<void> _download(String base) async {
    var have = await _open.exists() ? await _open.length() : 0;
    if (have > total) {
      await _open.delete();
      have = 0;
    }
    final client = _client()..connectionTimeout = const Duration(seconds: 15);
    final out = await _open.open(mode: FileMode.append);
    var told = DateTime.now();
    try {
      var start = 0;
      for (var i = 0; i < sizes.length; i++) {
        final end = start + sizes[i];
        if (have < end) {
          final skip = have - start, req = await client.getUrl(Uri.parse('$base$i'));
          if (skip > 0) req.headers.set(HttpHeaders.rangeHeader, 'bytes=$skip-');
          final r = await req.close().timeout(const Duration(seconds: 30));
          if (r.statusCode != 200 && r.statusCode != 206) throw HttpException('status ${r.statusCode}');
          var drop = r.statusCode == 200 ? skip : 0; // the server sent the part from its beginning
          await for (var chunk in r.timeout(const Duration(seconds: 30))) {
            if (_stop) return;
            if (drop >= chunk.length) {
              drop -= chunk.length;
              continue;
            }
            if (drop > 0) {
              chunk = chunk.sublist(drop);
              drop = 0;
            }
            if (have + chunk.length > end) throw const HttpException('too long');
            await out.writeFrom(chunk);
            have += chunk.length;
            final now = DateTime.now();
            if (now.difference(told).inMilliseconds > 200) {
              told = now;
              progress = have / total;
              notifyListeners();
            }
          }
          if (have != end) throw const HttpException('cut');
        }
        start = end;
      }
      progress = 1;
    } finally {
      await out.close();
      client.close(force: true);
    }
  }

  Future<void> remove() async {
    for (final f in [file, _open]) {
      if (await f.exists()) await f.delete();
    }
    ready = false;
    progress = 0;
    notifyListeners();
  }
}

Future<bool> _check((String, String) a) async => (await sha256.bind(File(a.$1).openRead()).first).toString() == a.$2;
