import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/arabic.dart';

/// One first name with its meaning.
class NameEntry {
  final String ar;
  final String en;

  /// 'm', 'f' or 'u' (used for both)
  final String gender;
  final String origin;
  final String root;
  final bool quran;
  final String meaningAr;
  final String meaningEn;
  final String famousAr;

  /// True when the meaning came from the AI on demand (not the reviewed list).
  final bool fromAi;

  final String key;
  final String nMeaning;

  NameEntry({
    required this.ar,
    this.en = '',
    this.gender = 'u',
    this.origin = '',
    this.root = '',
    this.quran = false,
    this.meaningAr = '',
    this.meaningEn = '',
    this.famousAr = '',
    this.fromAi = false,
  })  : key = Ar.nameKey(ar),
        nMeaning = Ar.norm(meaningAr);

  bool get isMale => gender == 'm' || gender == 'u';
  bool get isFemale => gender == 'f' || gender == 'u';
  bool get isArabic => origin.toLowerCase().contains('arabic');

  /// A recent coinage without a confirmed origin; its meaning text says so.
  bool get isModern => origin == 'Modern';

  /// Names from other languages (Persian, Turkish, Latin, Greek...).
  bool get isInternational => origin.isNotEmpty && !isArabic && !isModern;

  factory NameEntry.fromJson(Map<String, dynamic> j, {bool fromAi = false}) {
    var g = '${j['g'] ?? 'u'}'.toLowerCase();
    if (g != 'm' && g != 'f') g = 'u';
    return NameEntry(
      ar: '${j['ar'] ?? ''}'.trim(),
      en: '${j['en'] ?? ''}'.trim(),
      gender: g,
      origin: '${j['origin'] ?? ''}'.trim(),
      root: '${j['root'] ?? ''}'.trim(),
      quran: j['quran'] == true,
      meaningAr: '${j['meaning_ar'] ?? ''}'.trim(),
      meaningEn: '${j['meaning_en'] ?? ''}'.trim(),
      famousAr: '${j['famous_ar'] ?? ''}'.trim(),
      fromAi: fromAi || j['ai'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'ar': ar,
        'en': en,
        'g': gender,
        'origin': origin,
        'root': root,
        'quran': quran,
        'meaning_ar': meaningAr,
        'meaning_en': meaningEn,
        'famous_ar': famousAr,
        if (fromAi) 'ai': true,
      };
}

class NameHit {
  final NameEntry name;
  final int score;

  /// True when the query matched the meaning, not the name.
  final bool byMeaning;
  const NameHit(this.name, this.score, {this.byMeaning = false});
}

/// The bundled, reviewed names.
class NamesDb {
  final List<NameEntry> names;
  final Map<String, NameEntry> _byKey = {};

  NamesDb(List<NameEntry> list) : names = List.unmodifiable(list) {
    for (final n in names) {
      _byKey.putIfAbsent(n.key, () => n);
    }
  }

  static const asset = 'assets/data/names.json';

  static NamesDb parse(String json) {
    final raw = jsonDecode(json);
    final items = raw is Map ? (raw['names'] as List? ?? const []) : raw as List;
    final list = <NameEntry>[];
    final seen = <String>{};
    for (final x in items) {
      if (x is! Map) continue;
      final n = NameEntry.fromJson(Map<String, dynamic>.from(x));
      if (n.ar.isEmpty || n.meaningAr.isEmpty || !seen.add(n.key)) continue;
      list.add(n);
    }
    list.sort((a, b) => a.key.compareTo(b.key));
    return NamesDb(list);
  }

  static Future<NamesDb> load(AssetBundle bundle) async => compute(parse, await bundle.loadString(asset));

  NameEntry? find(String name) => _byKey[Ar.nameKey(name)];

  /// Names first (exact, prefix, inside), then names whose meaning contains the
  /// word, so "نور" also lists names meaning light.
  List<NameHit> search(String query, {String gender = '', int limit = 120}) {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final arabic = Ar.isArabic(q);
    final k = arabic ? Ar.nameKey(q) : q.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    final meaningWord = Ar.norm(q);
    if (k.isEmpty) return const [];
    final hits = <NameHit>[];
    for (final n in names) {
      if (gender == 'm' && !n.isMale) continue;
      if (gender == 'f' && !n.isFemale) continue;
      final target = arabic ? n.key : n.en.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
      var score = 0;
      if (target == k) {
        score = 100;
      } else if (target.startsWith(k)) {
        score = 80 - math.min(target.length - k.length, 20);
      } else if (k.length >= 2 && target.contains(k)) {
        score = 50;
      }
      if (score > 0) {
        hits.add(NameHit(n, score));
      } else if (arabic && meaningWord.length >= 3 && n.nMeaning.contains(meaningWord)) {
        hits.add(NameHit(n, 20, byMeaning: true));
      }
    }
    hits.sort((a, b) => b.score != a.score ? b.score.compareTo(a.score) : a.name.key.compareTo(b.name.key));
    return hits.length > limit ? hits.sublist(0, limit) : hits;
  }

  /// Names filtered by first letter, gender, Quranic and international origin.
  List<NameEntry> filter({String letter = '', String gender = '', bool quranOnly = false, bool intlOnly = false}) => [
        for (final n in names)
          if ((letter.isEmpty || Ar.letter(n.ar) == letter) &&
              (gender != 'm' || n.isMale) &&
              (gender != 'f' || n.isFemale) &&
              (!quranOnly || n.quran) &&
              (!intlOnly || n.isInternational))
            n
      ];

  List<NameEntry> named(Iterable<String> list) => [for (final n in list) ?find(n)];

  /// A random name for the suggestion card; [seed] makes it reproducible.
  NameEntry? random({String gender = '', String letter = '', int? seed}) {
    final pool = filter(letter: letter, gender: gender);
    if (pool.isEmpty) return null;
    return pool[math.Random(seed).nextInt(pool.length)];
  }

  /// A stable "name of the day" for everyone on the same date.
  NameEntry? ofTheDay(DateTime day) {
    if (names.isEmpty) return null;
    final d = DateTime(day.year, day.month, day.day).millisecondsSinceEpoch ~/ 86400000;
    return names[(d * 7919) % names.length];
  }
}

/// Loads the names once.
class NamesStore extends ChangeNotifier {
  NamesDb? db;
  Object? error;
  NamesStore();
  NamesStore.ready(NamesDb d) : db = d;
  bool get ready => db != null;

  Future<void> load(AssetBundle bundle) async {
    if (db != null) return;
    try {
      db = await NamesDb.load(bundle);
    } catch (e) {
      error = e;
      debugPrint('names: $e');
    }
    notifyListeners();
  }
}
