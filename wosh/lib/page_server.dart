import 'dart:io';

import 'package:flutter/services.dart';

const _types = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript; charset=utf-8',
  'mjs': 'text/javascript; charset=utf-8',
  'wasm': 'application/wasm',
  'woff2': 'font/woff2',
  'png': 'image/png',
  'task': 'application/octet-stream',
};

/// The file in the app for a request path, or null when it must not be served.
String? assetFor(String path) {
  final p = path == '/' ? '/index.html' : path;
  if (!RegExp(r'^(/[A-Za-z0-9_-]+)+\.[a-z0-9]+$').hasMatch(p)) return null;
  return _types.containsKey(p.split('.').last) ? 'web$p' : null;
}

String typeFor(String asset) => _types[asset.split('.').last] ?? 'application/octet-stream';

/// Serves the game's own files to the page inside the app, on this phone only.
/// A web page may open the camera only from a secure address, and 127.0.0.1 is one.
class PageServer {
  final HttpServer _server;
  PageServer._(this._server);

  /// The same port every time keeps the player's saved language and record; the others are spares.
  static const ports = [38471, 38472, 38473, 0];

  static Future<PageServer> start() async {
    Object? last;
    for (final port in ports) {
      try {
        final s = PageServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, port));
        s._server.listen(s._answer, onError: (_) {});
        return s;
      } on SocketException catch (e) {
        last = e;
      }
    }
    throw StateError('no free port: $last');
  }

  String get origin => 'http://127.0.0.1:${_server.port}';

  Future<void> _answer(HttpRequest q) async {
    final r = q.response;
    try {
      final asset = q.method == 'GET' && q.headers.host == '127.0.0.1' ? assetFor(q.uri.path) : null;
      if (asset == null) {
        r.statusCode = HttpStatus.notFound;
      } else {
        final data = await rootBundle.load(asset);
        r.headers
          ..set(HttpHeaders.contentTypeHeader, typeFor(asset))
          ..set(HttpHeaders.cacheControlHeader, 'no-cache')
          ..contentLength = data.lengthInBytes;
        r.add(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      }
    } catch (_) {
      try {
        r.statusCode = HttpStatus.notFound;
      } catch (_) {
        // The answer had already started.
      }
    }
    try {
      await r.close();
    } catch (_) {
      // The page went away.
    }
  }

  Future<void> stop() => _server.close(force: true);
}
