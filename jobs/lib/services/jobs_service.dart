import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/job.dart';

/// Remote jobs from free public feeds that need no key and allow display with
/// attribution and a link back: Jobicy, Remote OK and Arbeitnow.
class JobsService {
  final http.Client _client;
  final Map<String, (DateTime, List<Job>)> _cache = {};
  static const ttl = Duration(minutes: 30);

  JobsService({http.Client? client}) : _client = client ?? http.Client();

  static const _headers = {
    'Accept': 'application/json',
    'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AiJobs/1.0',
  };

  /// Searches all feeds; a feed that fails is skipped. Throws only when every
  /// feed failed (so the screen can show an offline state).
  Future<List<Job>> search(String keyword) async {
    final key = keyword.trim().toLowerCase();
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.$1) < ttl) return hit.$2;

    var failures = 0;
    Future<List<Job>> guard(Future<List<Job>> f) => f.timeout(const Duration(seconds: 20)).catchError((_) {
          failures++;
          return <Job>[];
        });
    final parts = await Future.wait([guard(_jobicy(key)), guard(_remoteOk(key)), guard(_arbeitnow(key))]);
    if (failures == parts.length) throw Exception('all feeds failed');
    final seen = <String>{};
    final all = <Job>[
      for (final list in parts)
        for (final j in list)
          if (seen.add('${j.title.toLowerCase()}|${j.company.toLowerCase()}')) j,
    ];
    final filtered = key.isEmpty ? all : all.where((j) => matches(j, key)).toList();
    filtered.sort((a, b) => (b.posted ?? DateTime(2000)).compareTo(a.posted ?? DateTime(2000)));
    _cache[key] = (DateTime.now(), filtered);
    return filtered;
  }

  /// Every word of the query must appear in the title, tags or company.
  static bool matches(Job j, String query) {
    final hay = '${j.title} ${j.tags.join(' ')} ${j.company}'.toLowerCase();
    return query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.length > 1).every(hay.contains);
  }

  Future<dynamic> _get(String url) async {
    final r = await _client.get(Uri.parse(url), headers: _headers);
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  Future<List<Job>> _jobicy(String key) async {
    final tag = key.isEmpty ? '' : '&tag=${Uri.encodeQueryComponent(key)}';
    return parseJobicy(await _get('https://jobicy.com/api/v2/remote-jobs?count=50$tag'));
  }

  Future<List<Job>> _remoteOk(String key) async {
    final first = key.split(RegExp(r'\s+')).first;
    final tag = first.isEmpty ? '' : '?tag=${Uri.encodeQueryComponent(first)}';
    return parseRemoteOk(await _get('https://remoteok.com/api$tag'));
  }

  Future<List<Job>> _arbeitnow(String key) async => parseArbeitnow(await _get('https://www.arbeitnow.com/api/job-board-api'));

  static List<Job> parseJobicy(dynamic j) {
    final list = j is Map ? j['jobs'] : null;
    if (list is! List) return [];
    return [
      for (final e in list)
        if (e is Map && e['url'] != null && e['jobTitle'] != null)
          Job(
            id: 'jobicy-${e['id']}',
            title: htmlToText('${e['jobTitle']}'),
            company: htmlToText('${e['companyName'] ?? ''}'),
            location: '${e['jobGeo'] ?? 'Remote'}',
            url: '${e['url']}',
            source: 'Jobicy',
            sourceUrl: 'https://jobicy.com',
            description: '${e['jobDescription'] ?? e['jobExcerpt'] ?? ''}',
            posted: DateTime.tryParse('${e['pubDate'] ?? ''}'.replaceFirst(' ', 'T')),
            tags: [
              ..._strs(e['jobIndustry']),
              if (e['jobLevel'] != null && '${e['jobLevel']}' != 'Any') '${e['jobLevel']}',
            ],
            type: _strs(e['jobType']).join(', '),
            salary: _salary(e['annualSalaryMin'], e['annualSalaryMax'], '${e['salaryCurrency'] ?? 'USD'}'),
            logo: '${e['companyLogo'] ?? ''}',
          ),
    ];
  }

  static List<Job> parseRemoteOk(dynamic j) {
    if (j is! List) return [];
    return [
      for (final e in j)
        if (e is Map && e['position'] != null && e['url'] != null)
          Job(
            id: 'remoteok-${e['id']}',
            title: htmlToText('${e['position']}'),
            company: htmlToText('${e['company'] ?? ''}'),
            location: '${e['location'] ?? ''}'.trim().isEmpty ? 'Remote' : '${e['location']}',
            url: '${e['url']}',
            source: 'Remote OK',
            sourceUrl: 'https://remoteok.com',
            description: '${e['description'] ?? ''}',
            posted: DateTime.tryParse('${e['date'] ?? ''}'),
            tags: _strs(e['tags']).take(6).toList(),
            salary: _salary(e['salary_min'], e['salary_max'], 'USD'),
            logo: '${e['company_logo'] ?? e['logo'] ?? ''}',
          ),
    ];
  }

  static List<Job> parseArbeitnow(dynamic j) {
    final list = j is Map ? j['data'] : null;
    if (list is! List) return [];
    return [
      for (final e in list)
        if (e is Map && e['remote'] == true && e['url'] != null)
          Job(
            id: 'arbeitnow-${e['slug']}',
            title: htmlToText('${e['title'] ?? ''}'),
            company: htmlToText('${e['company_name'] ?? ''}'),
            location: 'Remote · ${e['location'] ?? ''}'.trim(),
            url: '${e['url']}',
            source: 'Arbeitnow',
            sourceUrl: 'https://www.arbeitnow.com',
            description: '${e['description'] ?? ''}',
            posted: e['created_at'] is num
                ? DateTime.fromMillisecondsSinceEpoch(((e['created_at'] as num) * 1000).round(), isUtc: true)
                : null,
            tags: _strs(e['tags']).take(6).toList(),
            type: _strs(e['job_types']).join(', '),
          ),
    ];
  }

  static List<String> _strs(Object? v) =>
      v is List ? [for (final x in v) if (x != null && '$x'.trim().isNotEmpty) htmlToText('$x')] : const [];

  static String _salary(Object? min, Object? max, String cur) {
    num? n(Object? v) => v is num ? v : num.tryParse('${v ?? ''}');
    final a = n(min), b = n(max);
    String k(num v) => v >= 1000 ? '${(v / 1000).round()}k' : '${v.round()}';
    if ((a ?? 0) <= 0 && (b ?? 0) <= 0) return '';
    if ((a ?? 0) > 0 && (b ?? 0) > 0) return '${k(a!)}–${k(b!)} $cur';
    return '${k((a ?? 0) > 0 ? a! : b!)} $cur';
  }
}
