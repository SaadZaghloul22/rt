import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/arabic.dart';

/// The two classical books bundled with the app.
enum Source { nabulsi, ibnSirin }

class Section {
  final int id;
  final Source source;
  final String name;
  const Section(this.id, this.source, this.name);
}

/// One headword with its interpretation text.
class Entry {
  final int id;
  final String term;
  final String text;
  final Source source;
  final int section;

  /// Normalised term, its first word as a headword, and normalised text.
  final String nTerm;
  final String key;
  final String nText;

  Entry(this.id, this.term, this.text, this.source, this.section)
      : nTerm = Ar.norm(term),
        key = Ar.key(Ar.words(term).isEmpty ? '' : Ar.words(term).first),
        nText = Ar.norm(text);

  /// Stable reference for favourites and the journal (ids may shift between data versions).
  String get ref => '${source.index}:$term';
}

class SearchHit {
  final Entry entry;
  final int score;

  /// Start/end of the first match inside [Entry.text], or -1.
  final int at;
  final int len;
  const SearchHit(this.entry, this.score, this.at, this.len);
}

/// Bundled dictionary of al-Nabulsi's «تعطير الأنام» and Ibn Sirin's «منتخب الكلام».
class DreamDictionary {
  final List<Section> sections;
  final List<Entry> entries;
  final Map<String, List<int>> _byKey = {};
  final Map<String, Entry> _byRef = {};

  DreamDictionary(this.sections, this.entries) {
    for (final e in entries) {
      _byKey.putIfAbsent(e.key, () => []).add(e.id);
      _byRef[e.ref] = e;
    }
  }

  static const asset = 'assets/data/dreams.json.gz';

  /// Parses the gzipped asset; run through [compute] to keep the UI smooth.
  static DreamDictionary parse(Uint8List gz) {
    final j = jsonDecode(utf8.decode(gzip.decode(gz))) as Map<String, dynamic>;
    final secs = <Section>[];
    final rawSecs = j['sections'] as List;
    for (var i = 0; i < rawSecs.length; i++) {
      final s = rawSecs[i] as Map<String, dynamic>;
      secs.add(Section(i, s['s'] == 'nab' ? Source.nabulsi : Source.ibnSirin, '${s['n']}'));
    }
    final list = <Entry>[];
    for (final r in j['entries'] as List) {
      final row = r as List;
      list.add(Entry(list.length, '${row[0]}', '${row[1]}', (row[2] as int) == 0 ? Source.nabulsi : Source.ibnSirin, row[3] as int));
    }
    return DreamDictionary(secs, list);
  }

  static Future<DreamDictionary> load(AssetBundle bundle) async {
    final data = await bundle.load(asset);
    return compute(parse, data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
  }

  Entry? byRef(String ref) => _byRef[ref];

  List<Section> sectionsOf(Source s) => sections.where((x) => x.source == s).toList();

  List<Entry> inSection(int sectionId) => entries.where((e) => e.section == sectionId).toList();

  /// A regular expression for [key] at the start of a word, allowing attached
  /// particles and the article; short keys must also end the word (or take a
  /// pronoun suffix) so "دم" does not match inside "قدم".
  static RegExp wordPattern(String key) {
    const l = 'ء-ي';
    final k = RegExp.escape(key);
    final end = key.length <= 2 ? '(?=(?:ه|ها|هم|ي|ك|ا|ين|ان)?(?![$l]))' : '';
    return RegExp('(?<![$l])(?:و|ف|ب|ل|ك)?(?:ال|لل)?$k$end');
  }

  /// Ranked search. The headword decides most of the score; text occurrences
  /// order the rest. Every query word must appear in the entry.
  List<SearchHit> search(String query, {int limit = 80}) {
    var qWords = Ar.words(query).where((w) => !Ar.stop.contains(w)).toList();
    if (qWords.isEmpty) qWords = Ar.words(query);
    if (qWords.isEmpty) return const [];
    final keys = qWords.map(Ar.key).toList();
    final first = keys.first;
    final firstAlts = {first, ...?Ar.synonyms[first], ...?Ar.synonyms[qWords.first]};
    final patterns = [for (final k in keys) wordPattern(k)];
    final phrase = keys.join(' ');
    final hits = <SearchHit>[];
    for (final e in entries) {
      var score = 0;
      if (e.nTerm == phrase || Ar.key(e.nTerm) == phrase) {
        score += 120;
      } else if (firstAlts.contains(e.key)) {
        score += 100;
      } else if (e.key.startsWith(first) && first.length >= 3) {
        score += 70;
      } else if (patterns.first.hasMatch(e.nTerm)) {
        score += 50;
      }
      var all = true;
      var count = 0;
      int at = -1;
      int len = 0;
      for (var i = 0; i < keys.length; i++) {
        final inTerm = patterns[i].hasMatch(e.nTerm) || (i == 0 && score >= 100);
        final ms = patterns[i].allMatches(e.nText).take(6).toList();
        if (ms.isEmpty && !inTerm) {
          all = false;
          break;
        }
        count += ms.length;
        if (at < 0 && ms.isNotEmpty) {
          at = ms.first.start;
          len = ms.first.end - ms.first.start;
        }
      }
      if (!all) continue;
      score += math.min(count, 12) * 2;
      if (score <= 0) continue;
      hits.add(SearchHit(e, score, at, len));
    }
    hits.sort((a, b) {
      final c = b.score.compareTo(a.score);
      if (c != 0) return c;
      final s = a.entry.source.index.compareTo(b.entry.source.index);
      if (s != 0) return s;
      return a.entry.term.length.compareTo(b.entry.term.length);
    });
    return hits.length > limit ? hits.sublist(0, limit) : hits;
  }

  /// Symbols named in a dream, in the order they appear, best headword first
  /// (al-Nabulsi's alphabetical entries before Ibn Sirin's chapters).
  List<Entry> symbolsIn(String dream, {int max = 6}) {
    final found = <Entry>[];
    final used = <String>{};
    for (final w in Ar.words(dream)) {
      if (w.length < 2 || Ar.stop.contains(w)) continue;
      for (final v in Ar.variants(w)) {
        if (Ar.stop.contains(v) || used.contains(v)) continue;
        final ids = _byKey[v];
        if (ids == null) continue;
        final options = ids.map((i) => entries[i]).toList()
          ..sort((a, b) {
            final s = a.source.index.compareTo(b.source.index);
            if (s != 0) return s;
            return a.term.length.compareTo(b.term.length);
          });
        final pick = options.firstWhere((e) => !found.contains(e), orElse: () => options.first);
        used.add(v);
        if (!found.contains(pick)) found.add(pick);
        break;
      }
      if (found.length >= max) break;
    }
    return found;
  }

  static final _clause = RegExp(
      r'(?=\s(?:و|ف)?(?:من رأى|ومن رأى|إن رأى|من رآ|من كان|قيل|أما|ربما|إن كان|إذا رأى|رؤية|رؤيا|كذلك)(?![ء-ي]))');

  /// The clauses of [e] most relevant to [dream], in book order, up to [maxChars].
  static String excerpt(Entry e, String dream, {int maxChars = 650}) {
    final parts = e.text.split(_clause).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
    if (parts.length <= 1 || e.text.length <= maxChars) {
      return e.text.length <= maxChars ? e.text : '${e.text.substring(0, maxChars)}…';
    }
    final words = Ar.words(dream).where((w) => w.length >= 3 && !Ar.stop.contains(w)).map(Ar.key).toSet();
    final scored = <(int, int)>[];
    for (var i = 0; i < parts.length; i++) {
      final n = Ar.norm(parts[i]);
      var s = 0;
      for (final w in words) {
        if (n.contains(w)) s++;
      }
      scored.add((i, i == 0 ? s + 1 : s));
    }
    scored.sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1));
    final keep = <int>[];
    var total = 0;
    for (final (i, _) in scored) {
      if (total + parts[i].length > maxChars && keep.isNotEmpty) continue;
      keep.add(i);
      total += parts[i].length + 1;
      if (total >= maxChars) break;
    }
    keep.sort();
    final out = keep.map((i) => parts[i]).join(' … ');
    return out.length <= maxChars + 120 ? out : '${out.substring(0, maxChars)}…';
  }
}

/// Loads the dictionary once and tells the UI when it is ready.
class DictionaryStore extends ChangeNotifier {
  DreamDictionary? dict;
  Object? error;

  DictionaryStore();

  /// For tests and screenshots: already loaded.
  DictionaryStore.ready(DreamDictionary d) : dict = d;

  bool get ready => dict != null;

  Future<void> load(AssetBundle bundle) async {
    if (dict != null) return;
    try {
      dict = await DreamDictionary.load(bundle);
      error = null;
    } catch (e) {
      error = e;
      debugPrint('dictionary: $e');
    }
    notifyListeners();
  }
}
