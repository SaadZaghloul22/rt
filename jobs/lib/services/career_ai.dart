import 'dart:convert';

import '../data/cv.dart';
import '../data/job.dart';
import 'ai_service.dart';

class SearchPlan {
  final List<String> titlesAr;
  final List<String> titlesEn;
  final List<String> keywords;
  final List<String> tips;
  const SearchPlan({this.titlesAr = const [], this.titlesEn = const [], this.keywords = const [], this.tips = const []});
  bool get isEmpty => titlesAr.isEmpty && titlesEn.isEmpty;
}

class MatchResult {
  final int score;
  final List<String> strengths;
  final List<String> gaps;
  final String advice;
  const MatchResult(this.score, this.strengths, this.gaps, this.advice);
}

class QA {
  final String q;
  final String a;
  const QA(this.q, this.a);
}

/// The career tasks the app asks the model for. Each prompt pins the output
/// language and, where the app parses the answer, a strict JSON shape.
class CareerAi {
  final AiBackend backend;
  CareerAi(this.backend);

  static String _langName(String lang) => lang == 'en' ? 'English' : 'Arabic (Modern Standard Arabic)';

  static const _system =
      'You are an expert career coach and professional CV writer for job seekers in Saudi Arabia, the UAE, '
      'the Gulf and the wider Arab world. You write truthful, concise, professional content. Never invent '
      'employers, degrees, certificates or numbers the user did not give; when a figure would help, write a '
      'placeholder like [X%] for the user to fill. Avoid anything offensive, discriminatory or unsafe.';

  Future<String> _ask(String prompt, {bool json = false}) => backend.complete([
        {'role': 'system', 'content': _system},
        {'role': 'user', 'content': prompt},
      ], json: json);

  Future<String> summary(Cv cv) async {
    final out = await _ask('Write a professional CV summary (3 to 4 sentences, under 70 words) in ${_langName(cv.lang)} '
        'for this person. Return only the summary text, no title, no quotes.\n\n${cv.toPlainText()}');
    return cleanProse(out).replaceAll(RegExp(r'^"|"$'), '');
  }

  Future<List<String>> improveBullets(Experience e, String lang, String targetTitle) async {
    final given = e.bullets.where((b) => b.trim().isNotEmpty).join('\n');
    final out = await _ask('Rewrite and improve the achievement bullet points for this job in ${_langName(lang)}. '
        'Start each with a strong action verb, keep them truthful, 3 to 5 bullets, each under 22 words. '
        '${given.isEmpty ? 'The user gave no bullets: write typical responsibilities for this role. ' : ''}'
        'Return JSON: {"bullets": ["...", "..."]}.\n\n'
        'Role: ${e.role}\nCompany: ${e.company}\nTarget job: $targetTitle\nCurrent bullets:\n$given',
        json: true);
    final j = extractJson(out);
    final list = jsonStrings(j is Map ? j['bullets'] : j);
    return list.isNotEmpty ? list.take(6).toList() : jsonStrings(cleanProse(out)).take(6).toList();
  }

  Future<List<String>> suggestSkills(Cv cv) async {
    final out = await _ask('Suggest 10 relevant skills (mix of hard and soft skills, each 1 to 4 words) in ${_langName(cv.lang)} '
        'for this CV. Do not repeat skills it already lists. Return JSON: {"skills": ["..."]}.\n\n${cv.toPlainText()}',
        json: true);
    final j = extractJson(out);
    final have = cv.skills.map((s) => s.toLowerCase()).toSet();
    return jsonStrings(j is Map ? j['skills'] : j).where((s) => s.length <= 40 && !have.contains(s.toLowerCase())).take(12).toList();
  }

  Future<Cv> translate(Cv cv, String to) async {
    final src = cv.toJson()..remove('template');
    final out = await _ask('Translate this CV JSON into ${_langName(to)}. Keep the exact same JSON keys and structure, '
        'translate values only, keep emails, phone numbers and dates unchanged, use natural professional wording. '
        'Return only the JSON.\n\n${_jsonish(src)}',
        json: true);
    final j = extractJson(out);
    if (j is! Map) throw AiException();
    final t = Cv.fromJson(Map<String, dynamic>.from(j));
    t
      ..lang = to
      ..template = cv.template
      ..email = cv.email
      ..phone = cv.phone;
    if (t.isEmpty) throw AiException();
    return t;
  }

  Future<SearchPlan> searchPlan(String target, String country, String uiLang, {Cv? cv}) async {
    final out = await _ask('A job seeker wants work in $country. Their target: "$target".\n'
        '${cv != null && !cv.isEmpty ? 'Their CV:\n${cv.toPlainText()}\n' : ''}'
        'Suggest the best job titles to search for: 6 in Arabic as used in Gulf job ads, and the 6 matching '
        'English titles as used on LinkedIn and Bayt. Add 6 short search keywords (English) and 4 practical '
        'tips for finding this job in $country, written in ${_langName(uiLang)}. '
        'Return JSON: {"titles_ar": [], "titles_en": [], "keywords": [], "tips": []}.',
        json: true);
    final j = extractJson(out);
    if (j is! Map) throw AiException();
    return SearchPlan(
      titlesAr: jsonStrings(j['titles_ar']).take(8).toList(),
      titlesEn: jsonStrings(j['titles_en']).take(8).toList(),
      keywords: jsonStrings(j['keywords']).take(8).toList(),
      tips: jsonStrings(j['tips']).take(6).toList(),
    );
  }

  Future<MatchResult> match(Cv cv, String jobText, String uiLang) async {
    final out = await _ask('Compare this CV with the job ad. Score the fit from 0 to 100, list up to 4 strengths and up '
        'to 4 gaps, and give one paragraph of advice on how to improve the application. Write the lists and advice '
        'in ${_langName(uiLang)}. Return JSON: {"score": 0, "strengths": [], "gaps": [], "advice": ""}.\n\n'
        'CV:\n${cv.toPlainText()}\n\nJob ad:\n${_cut(jobText, 3500)}',
        json: true);
    final j = extractJson(out);
    if (j is! Map) throw AiException();
    final raw = j['score'];
    final score = (raw is num ? raw.round() : int.tryParse('$raw'.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).clamp(0, 100);
    return MatchResult(score, jsonStrings(j['strengths']).take(5).toList(), jsonStrings(j['gaps']).take(5).toList(),
        cleanProse('${j['advice'] ?? ''}'));
  }

  Future<String> coverLetter(Cv cv, String jobText, String lang) async {
    final out = await _ask('Write a short, warm and professional cover letter (150 to 220 words) in ${_langName(lang)} '
        'for this candidate applying to the job below. Use only facts from the CV. No placeholders for the '
        'candidate name: sign with their name. Return only the letter.\n\n'
        'CV:\n${cv.toPlainText()}\n\nJob:\n${_cut(jobText, 3000)}');
    return cleanProse(out);
  }

  Future<List<QA>> interview(String title, String lang, {String? jobText}) async {
    final out = await _ask('Prepare a candidate for a job interview for "$title"'
        '${jobText != null && jobText.trim().isNotEmpty ? ' (job ad below)' : ''}. Give 8 likely interview questions '
        '(mix of behavioural, technical and Gulf-market questions such as notice period or relocation) with a strong '
        'model answer for each (2 to 4 sentences, using the STAR method where it fits), in ${_langName(lang)}. '
        'Return JSON: {"items": [{"q": "", "a": ""}]}.'
        '${jobText != null && jobText.trim().isNotEmpty ? '\n\nJob ad:\n${_cut(jobText, 2500)}' : ''}',
        json: true);
    final j = extractJson(out);
    final items = j is Map ? j['items'] : j;
    if (items is! List) throw AiException();
    final res = <QA>[];
    for (final it in items) {
      if (it is Map) {
        final q = cleanProse('${it['q'] ?? it['question'] ?? ''}');
        final a = cleanProse('${it['a'] ?? it['answer'] ?? ''}');
        if (q.isNotEmpty) res.add(QA(q, a));
      }
    }
    if (res.isEmpty) throw AiException();
    return res;
  }

  /// Short translated digest of a (usually English) job ad.
  Future<String> digest(String jobText, String lang) async {
    final out = await _ask('Summarise this job ad in ${_langName(lang)}: one line about the role, then the key '
        'requirements and benefits as short bullet lines starting with "• ". Under 140 words. Return only the text.\n\n'
        '${_cut(jobText, 4000)}');
    return cleanProse(out);
  }

  static String jobText(Job j) => '${j.title}\n${j.company}\n${j.location}\n${j.plainDescription}';
}

String _cut(String s, int n) => s.length <= n ? s : s.substring(0, n);

String _jsonish(Map<String, dynamic> m) => const JsonEncoder.withIndent(' ').convert(m);
