import '../data/names.dart';
import 'ai_service.dart';

/// Looks up a name that is not in the bundled list. The answer is marked as AI
/// and the model must say when it is unsure instead of inventing a meaning.
class NameAi {
  final AiBackend ai;
  NameAi(this.ai);

  static const system =
      'You are an expert in Arabic onomastics and lexicography (Lisan al-Arab, al-Qamus al-Muhit). '
      'Explain the given first name. Never invent: if the name is unknown or you are unsure, set "known" to false. '
      'No religious rulings, personality claims, numerology or fortune telling. '
      'Return ONLY JSON: {"known": true|false, "ar": the name in Arabic script, "en": common English spelling, '
      '"g": "m"|"f"|"u", "origin": "Arabic"|"Quranic Arabic"|"Persian"|"Turkish"|"Hebrew"|"Aramaic"|"Greek"|"Latin"|"English"|"other", '
      '"root": Arabic root letters or "", "quran": true|false, "meaning_ar": 1-2 short sentences in Modern Standard Arabic, '
      '"meaning_en": 1-2 short English sentences, "famous_ar": short note on a famous bearer or ""}';

  /// Returns null when the model says it does not know the name.
  Future<NameEntry?> lookup(String name) async {
    final raw = await ai.complete([
      {'role': 'system', 'content': system},
      {'role': 'user', 'content': 'Name: ${name.trim()}'},
    ], json: true);
    final j = extractJson(raw);
    if (j is! Map) throw AiException(detail: 'not json');
    if (j['known'] == false) return null;
    final m = Map<String, dynamic>.from(j);
    if ('${m['ar'] ?? ''}'.trim().isEmpty) m['ar'] = name.trim();
    final n = NameEntry.fromJson(m, fromAi: true);
    if (n.meaningAr.isEmpty && n.meaningEn.isEmpty) return null;
    return n;
  }
}
