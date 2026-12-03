import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Raised when no AI answer could be obtained; [busy] means the free service is
/// rate-limiting us, so the user should simply try again in a few seconds.
class AiException implements Exception {
  final bool busy;
  final bool offline;
  final String detail;
  AiException({this.busy = false, this.offline = false, this.detail = ''});
  @override
  String toString() => 'AiException(busy: $busy, offline: $offline, $detail)';
}

/// Anything that can turn chat messages into text. Swapping the provider later
/// (for a keyed service behind a proxy) means one new class, nothing else.
abstract class AiBackend {
  Future<String> complete(List<Map<String, String>> messages, {bool json = false});
}

/// Pollinations.ai — a free, key-less text API. Anonymous use is rate-limited per
/// device IP, so calls are spaced out and retried with back-off.
class PollinationsBackend implements AiBackend {
  final http.Client _client;
  final Duration minGap;
  final Duration timeout;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void> _queue = Future.value();

  static const referrer = 'tafsir-ahlam';

  PollinationsBackend({http.Client? client, this.minGap = const Duration(seconds: 3), this.timeout = const Duration(seconds: 75)})
      : _client = client ?? http.Client();

  @override
  Future<String> complete(List<Map<String, String>> messages, {bool json = false}) {
    // One request at a time: the anonymous tier rejects bursts.
    final done = Completer<String>();
    _queue = _queue.then((_) async {
      try {
        done.complete(await _run(messages, json));
      } catch (e, s) {
        done.completeError(e, s);
      }
    });
    return done.future;
  }

  Future<String> _run(List<Map<String, String>> messages, bool json) async {
    var busy = false;
    var offline = true;
    final seen = <String>[];
    const waits = [0, 5, 12, 20];
    for (var attempt = 0; attempt < waits.length; attempt++) {
      if (waits[attempt] > 0) await Future.delayed(Duration(seconds: waits[attempt]));
      final gap = DateTime.now().difference(_last);
      if (gap < minGap) await Future.delayed(minGap - gap);
      _last = DateTime.now();
      try {
        final text = attempt.isEven ? await _openAi(messages, json) : await _plain(messages);
        if (text.trim().isNotEmpty) return text.trim();
        offline = false;
      } on _Status catch (e) {
        offline = false;
        seen.add('${e.code}:${e.body}');
        // Other refusals fall through: the next attempt uses the other endpoint.
        if (e.code == 429 || e.code == 402 || e.code >= 500) busy = true;
      } on TimeoutException {
        seen.add('timeout');
        offline = false;
        busy = true;
      } catch (e) {
        // socket / TLS problems: likely no connection
        seen.add('$e');
      }
    }
    throw AiException(busy: busy, offline: offline, detail: seen.join(' | '));
  }

  static const _headers = {
    'Content-Type': 'application/json',
    'Accept': 'application/json, text/plain, */*',
    'User-Agent': 'Mozilla/5.0 (Linux; Android 14) TafsirAhlam/1.0',
  };

  /// OpenAI-compatible endpoint: JSON in, JSON out.
  Future<String> _openAi(List<Map<String, String>> messages, bool json) async {
    final body = <String, dynamic>{
      'model': 'openai',
      'messages': messages,
      'referrer': referrer,
      'private': true,
      if (json) 'response_format': {'type': 'json_object'},
    };
    final r = await _client
        .post(Uri.parse('https://text.pollinations.ai/openai'), headers: _headers, body: jsonEncode(body))
        .timeout(timeout);
    if (r.statusCode != 200) throw _Status(r.statusCode, utf8.decode(r.bodyBytes, allowMalformed: true));
    final raw = utf8.decode(r.bodyBytes);
    try {
      final j = jsonDecode(raw);
      final c = j['choices']?[0]?['message']?['content'];
      if (c is String) return c;
    } catch (_) {}
    return raw;
  }

  /// Plain endpoint: messages in, raw text out.
  Future<String> _plain(List<Map<String, String>> messages) async {
    final body = {'model': 'openai', 'messages': messages, 'referrer': referrer, 'private': true};
    final r = await _client
        .post(Uri.parse('https://text.pollinations.ai/'), headers: _headers, body: jsonEncode(body))
        .timeout(timeout);
    if (r.statusCode != 200) throw _Status(r.statusCode, utf8.decode(r.bodyBytes, allowMalformed: true));
    return utf8.decode(r.bodyBytes);
  }
}

class _Status implements Exception {
  final int code;
  final String body;
  _Status(this.code, String b) : body = b.length > 160 ? b.substring(0, 160) : b;
}

/// Pulls the first JSON object or array out of a model answer, tolerating
/// ```json fences and chatter around it.
dynamic extractJson(String text) {
  var t = text.trim();
  final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(t);
  if (fence != null) t = fence.group(1)!.trim();
  try {
    return jsonDecode(t);
  } catch (_) {}
  final starts = [t.indexOf('{'), t.indexOf('[')].where((i) => i >= 0).toList()..sort();
  for (final s in starts) {
    final open = t[s];
    final close = open == '{' ? '}' : ']';
    var depth = 0;
    var inStr = false;
    for (var i = s; i < t.length; i++) {
      final ch = t[i];
      if (inStr) {
        if (ch == '\\') {
          i++;
        } else if (ch == '"') {
          inStr = false;
        }
        continue;
      }
      if (ch == '"') {
        inStr = true;
      } else if (ch == open) {
        depth++;
      } else if (ch == close) {
        depth--;
        if (depth == 0) {
          try {
            return jsonDecode(t.substring(s, i + 1));
          } catch (_) {
            break;
          }
        }
      }
    }
  }
  return null;
}

List<String> jsonStrings(Object? v) {
  if (v is List) {
    return [
      for (final x in v)
        if (x is String && x.trim().isNotEmpty) _clean(x) else if (x is Map && x.values.isNotEmpty) _clean(x.values.first.toString())
    ].where((e) => e.isNotEmpty).toList();
  }
  if (v is String) {
    return v.split('\n').map(_clean).where((e) => e.isNotEmpty).toList();
  }
  return [];
}

String _clean(String s) => s.replaceFirst(RegExp(r'^\s*(?:[-*•▪◦]|\d+[.)])\s*'), '').replaceAll('**', '').trim();

/// Strips markdown decoration from free-text answers so they read as plain prose.
String cleanProse(String s) => s
    .replaceAll(RegExp(r'```[a-z]*'), '')
    .replaceAll('**', '')
    .replaceAll(RegExp(r'^#+\s*', multiLine: true), '')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();
