import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/job.dart';
import '../data/terms.dart';

/// Jobs from the daily world index published by jobs.maelumatii.com
/// (company job boards + open feeds + the site's own Gulf jobs).
///
/// * `meta.json` lists the countries and their job counts.
/// * `c/<CC>.json` is one country's jobs, newest first.
/// * Descriptions: feed and site jobs are in `d/<CC>/<bucket>.json`; jobs from
///   company boards are read live from the employer's public board when opened.
class WorldJobsService {
  static const base = 'https://jobs.maelumatii.com/api/v1';
  static const ttl = Duration(hours: 1);

  final http.Client _client;
  final Future<Directory?> Function()? _cacheDir;

  WorldJobsService({http.Client? client, Future<Directory?> Function()? cacheDir})
      : _client = client ?? http.Client(),
        _cacheDir = cacheDir;

  static const _headers = {'Accept': 'application/json', 'User-Agent': 'JobSearchAI/1.2 (Android)'};

  WorldMeta? _meta;
  DateTime? _metaAt;
  final Map<String, _Shard> _shards = {};
  final Map<String, Future<_Shard>> _inflight = {};
  final Map<String, String> _desc = {};

  WorldMeta? get meta => _meta;

  /// Jobs already loaded for [cc] (null when not loaded yet).
  List<Job>? cached(String cc) => _shards[cc]?.jobs;

  Future<WorldMeta> loadMeta({bool force = false}) async {
    if (!force && _meta != null && _metaAt != null && DateTime.now().difference(_metaAt!) < ttl) return _meta!;
    try {
      final body = await _get('$base/meta.json', cacheName: 'meta.json');
      _meta = WorldMeta.parse(jsonDecode(body));
      _metaAt = DateTime.now();
    } catch (e) {
      if (_meta != null) return _meta!;
      final disk = await _readCache('meta.json');
      if (disk == null) rethrow;
      _meta = WorldMeta.parse(jsonDecode(disk.body));
    }
    return _meta!;
  }

  /// All jobs for a country code (or `REMOTE`).
  Future<List<Job>> country(String cc, {bool force = false}) async {
    final hit = _shards[cc];
    if (!force && hit != null && DateTime.now().difference(hit.at) < ttl) return hit.jobs;
    final f = _inflight[cc] ??= _loadShard(cc, force).whenComplete(() {
      // block body: returning the removed future here would make it wait on itself
      _inflight.remove(cc);
    });
    return (await f).jobs;
  }

  Future<_Shard> _loadShard(String cc, bool force) async {
    final name = 'c_$cc.json';
    if (_shards[cc] == null && !force) {
      // show the last copy at once; the caller refreshes after the first paint
      final disk = await _readCache(name);
      if (disk != null && DateTime.now().difference(disk.at) < ttl) {
        final s = _Shard(await _parse(disk.body, cc), _bucketsOf(disk.body), disk.at);
        return _shards[cc] = s;
      }
    }
    try {
      final body = await _get('$base/c/$cc.json', cacheName: name);
      final s = _Shard(await _parse(body, cc), _bucketsOf(body), DateTime.now());
      return _shards[cc] = s;
    } catch (e) {
      if (_shards[cc] != null) return _shards[cc]!;
      final disk = await _readCache(name);
      if (disk == null) rethrow;
      return _shards[cc] = _Shard(await _parse(disk.body, cc), _bucketsOf(disk.body), disk.at);
    }
  }

  static int _bucketsOf(String body) {
    final m = RegExp(r'^\{"n":(\d+)').firstMatch(body);
    return int.tryParse(m?.group(1) ?? '') ?? 1;
  }

  static Future<List<Job>> _parse(String body, String cc) =>
      body.length > 200000 ? compute(_parseIsolate, [body, cc]) : Future.value(parseShard(body, cc));

  static List<Job> _parseIsolate(List<String> a) => parseShard(a[0], a[1]);

  /// Parses `c/<CC>.json` into jobs. Rows: i id, t title, c company, l location,
  /// y type (F/P/C/I), p date, u url, g field, s source, b board, x board job id,
  /// a original ad (site jobs), r remote, d description in buckets (1, or the
  /// country whose buckets hold it), k country when it differs from [cc].
  static List<Job> parseShard(String body, String cc) {
    final d = jsonDecode(body);
    final list = d is Map ? d['jobs'] : null;
    if (list is! List) return const [];
    final out = <Job>[];
    for (final e in list) {
      if (e is! Map) continue;
      final id = '${e['i'] ?? ''}', title = '${e['t'] ?? ''}', url = '${e['u'] ?? ''}';
      if (id.isEmpty || title.isEmpty || !url.startsWith('http')) continue;
      final k = '${e['k'] ?? cc}';
      final loc = '${e['l'] ?? ''}';
      final company = '${e['c'] ?? ''}';
      final g = '${e['g'] ?? 'other'}';
      final remote = e['r'] == 1;
      final dv = e['d'];
      out.add(Job(
        id: '${Job.worldPrefix}$id',
        title: title,
        company: company,
        url: url,
        source: '${e['s'] ?? ''}',
        sourceUrl: '${e['a'] ?? ''}',
        location: loc,
        posted: DateTime.tryParse('${e['p'] ?? ''}'),
        type: '${e['y'] ?? ''}',
        country: k,
        category: g,
        board: '${e['b'] ?? ''}',
        boardJobId: '${e['x'] ?? ''}',
        remote: remote,
        descIn: dv == 1 ? cc : (dv is String ? dv : ''),
        hay: buildHay(title, company, loc, g, k),
      ));
    }
    return out;
  }

  /// Full description for a world job (plain text), or '' when none is found.
  Future<String> description(Job j) async {
    final hit = _desc[j.id];
    if (hit != null) return hit;
    var text = '';
    try {
      if (j.descIn.isNotEmpty) {
        text = await _fromBuckets(j);
      } else {
        text = await _fromBoard(j);
      }
    } catch (_) {}
    if (text.isNotEmpty) _desc[j.id] = text;
    return text;
  }

  Future<String> _fromBuckets(Job j) async {
    final cc = j.descIn;
    if (_shards[cc] == null) await country(cc);
    final n = _shards[cc]?.buckets ?? 1;
    final raw = j.id.substring(Job.worldPrefix.length);
    final b = crc32(utf8.encode(raw)) % (n < 1 ? 1 : n);
    final body = await _get('$base/d/$cc/$b.json', cacheName: 'd_${cc}_$b.json');
    final m = jsonDecode(body);
    return m is Map ? '${m[raw] ?? ''}' : '';
  }

  Future<String> _fromBoard(Job j) async {
    final b = j.board, x = j.boardJobId;
    if (b.isEmpty || x.isEmpty) return '';
    switch (j.source) {
      case 'gh':
        final d = jsonDecode(await _get('https://boards-api.greenhouse.io/v1/boards/$b/jobs/$x'));
        return htmlToText(_unescapeHtml('${d['content'] ?? ''}'));
      case 'lever':
        final d = jsonDecode(await _get('https://api.lever.co/v0/postings/$b/$x'));
        final lists = (d['lists'] is List ? d['lists'] as List : const [])
            .whereType<Map>()
            .map((l) => '${l['text'] ?? ''}\n${htmlToText('${l['content'] ?? ''}')}')
            .join('\n\n');
        return [htmlToText('${d['description'] ?? d['descriptionPlain'] ?? ''}'), lists, htmlToText('${d['additional'] ?? ''}')]
            .where((s) => s.trim().isNotEmpty)
            .join('\n\n');
      case 'sr':
        final d = jsonDecode(await _get('https://api.smartrecruiters.com/v1/companies/$b/postings/$x'));
        final secs = (d['jobAd'] is Map ? d['jobAd']['sections'] : null);
        if (secs is! Map) return '';
        return ['companyDescription', 'jobDescription', 'qualifications', 'additionalInformation']
            .map((k) => secs[k])
            .whereType<Map>()
            .map((s) => '${s['title'] ?? ''}\n${htmlToText('${s['text'] ?? ''}')}'.trim())
            .where((s) => s.isNotEmpty)
            .join('\n\n');
      case 'wk':
        final d = jsonDecode(await _get('https://apply.workable.com/api/v2/accounts/$b/jobs/$x'));
        return ['description', 'requirements', 'benefits']
            .map((k) => htmlToText('${d[k] ?? ''}'))
            .where((s) => s.isNotEmpty)
            .join('\n\n');
      case 'rc':
        final d = jsonDecode(await _get('https://$b.recruitee.com/api/offers/$x'));
        final o = d is Map && d['offer'] is Map ? d['offer'] : d;
        return [htmlToText('${o['description'] ?? ''}'), htmlToText('${o['requirements'] ?? ''}')]
            .where((s) => s.isNotEmpty)
            .join('\n\n');
      case 'ashby':
        final d = jsonDecode(await _get('https://api.ashbyhq.com/posting-api/job-board/$b'));
        final jobs = d is Map && d['jobs'] is List ? d['jobs'] as List : const [];
        final m = jobs.whereType<Map>().where((e) => '${e['id']}' == x).firstOrNull;
        if (m == null) return '';
        // keep the board's other descriptions: opening the next job there is instant
        for (final e in jobs.whereType<Map>()) {
          final t = htmlToText('${e['descriptionHtml'] ?? e['descriptionPlain'] ?? ''}');
          if (t.isNotEmpty) _desc['${Job.worldPrefix}ashby-$b-${e['id']}'] = t;
        }
        return htmlToText('${m['descriptionHtml'] ?? m['descriptionPlain'] ?? ''}');
    }
    return '';
  }

  static String _unescapeHtml(String s) => s.contains('&lt;')
      ? s.replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&quot;', '"').replaceAll('&#39;', "'").replaceAll('&amp;', '&')
      : s;

  // ------------------------------------------------------------------ http + disk cache
  Future<String> _get(String url, {String? cacheName}) async {
    final r = await _client.get(Uri.parse(url), headers: _headers).timeout(const Duration(seconds: 25));
    if (r.statusCode != 200) throw HttpException('HTTP ${r.statusCode}', uri: Uri.parse(url));
    final body = utf8.decode(r.bodyBytes);
    if (cacheName != null) unawaited(_writeCache(cacheName, body));
    return body;
  }

  Future<File?> _file(String name) async {
    try {
      final dir = await _cacheDir?.call();
      if (dir == null) return null;
      final d = Directory('${dir.path}/world');
      if (!d.existsSync()) d.createSync(recursive: true);
      return File('${d.path}/$name');
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(String name, String body) async {
    try {
      final f = await _file(name);
      await f?.writeAsString(body, flush: true);
    } catch (_) {}
  }

  Future<({String body, DateTime at})?> _readCache(String name) async {
    try {
      final f = await _file(name);
      if (f == null || !f.existsSync()) return null;
      return (body: await f.readAsString(), at: f.lastModifiedSync());
    } catch (_) {
      return null;
    }
  }

  // ------------------------------------------------------------------ search
  /// Filters [all] by [query] (Arabic or English) and [category]. When nothing
  /// matches every word, returns the jobs matching most words (`exact` false).
  static ({List<Job> jobs, bool exact}) search(List<Job> all, {String query = '', String category = ''}) {
    final pool = category.isEmpty ? all : all.where((j) => j.category == category).toList();
    final groups = queryGroups(query);
    if (groups.isEmpty) return (jobs: pool, exact: true);
    // short words (hr, qa, it) must be whole words, longer ones may be stems
    bool has(String hay, String w) => w.length <= 3 ? hay.contains(' $w ') : hay.contains(w);
    bool hit(Job j, List<String> g) => g.any((w) => has(j.hay, w));
    final exact = pool.where((j) => groups.every((g) => hit(j, g))).toList();
    if (exact.isNotEmpty || groups.length == 1) return (jobs: exact, exact: true);
    final scored = <(Job, int)>[];
    for (final j in pool) {
      final n = groups.where((g) => hit(j, g)).length;
      if (n > 0) scored.add((j, n));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return (jobs: [for (final s in scored) s.$1], exact: false);
  }
}

class _Shard {
  final List<Job> jobs;
  final int buckets;
  final DateTime at;
  _Shard(this.jobs, this.buckets, this.at);
}

class WorldMeta {
  final DateTime? updated;
  final int total;

  /// Country code → jobs available in the app, largest first.
  final Map<String, int> countries;
  const WorldMeta({this.updated, this.total = 0, this.countries = const {}});

  static WorldMeta parse(dynamic j) {
    if (j is! Map) return const WorldMeta();
    final c = j['countries'];
    return WorldMeta(
      updated: DateTime.tryParse('${j['updated'] ?? ''}'.replaceFirst('Z', ':00Z')),
      total: (j['total'] as num?)?.toInt() ?? 0,
      countries: {
        if (c is Map)
          for (final e in c.entries)
            if (e.value is num && (e.value as num) > 0) '${e.key}': (e.value as num).toInt(),
      },
    );
  }
}

/// CRC-32 (IEEE), the same bucket hash the index builder uses (Python zlib.crc32).
int crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final b in bytes) {
    crc = _crcTable[(crc ^ b) & 0xFF] ^ (crc >> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

final List<int> _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});
