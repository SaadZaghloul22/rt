import '../data/dictionary.dart';
import 'ai_service.dart';

/// One symbol in a reading.
class SymbolNote {
  final String symbol;
  final String meaning;
  const SymbolNote(this.symbol, this.meaning);

  Map<String, dynamic> toJson() => {'s': symbol, 'm': meaning};
  factory SymbolNote.fromJson(Map<String, dynamic> j) => SymbolNote('${j['s'] ?? ''}', '${j['m'] ?? ''}');
}

/// The structured answer shown to the user and kept in the journal.
class DreamReading {
  final String summary;
  final List<SymbolNote> symbols;
  final String traditional;
  final String reflection;
  final String advice;

  /// True when the dream looks frightening or sad; the app then shows the
  /// Prophetic manners for a disliked dream.
  final bool disturbing;

  const DreamReading({
    required this.summary,
    this.symbols = const [],
    this.traditional = '',
    this.reflection = '',
    this.advice = '',
    this.disturbing = false,
  });

  bool get isEmpty => summary.isEmpty && traditional.isEmpty && symbols.isEmpty;

  Map<String, dynamic> toJson() => {
        'sum': summary,
        'sym': [for (final s in symbols) s.toJson()],
        'tr': traditional,
        'rf': reflection,
        'ad': advice,
        'bad': disturbing,
      };

  factory DreamReading.fromJson(Map<String, dynamic> j) => DreamReading(
        summary: '${j['sum'] ?? ''}',
        symbols: [
          for (final s in (j['sym'] as List? ?? const []))
            if (s is Map) SymbolNote.fromJson(Map<String, dynamic>.from(s))
        ],
        traditional: '${j['tr'] ?? ''}',
        reflection: '${j['rf'] ?? ''}',
        advice: '${j['ad'] ?? ''}',
        disturbing: j['bad'] == true,
      );

  /// Plain text for sharing.
  String asText({required String symbolsTitle, required String traditionalTitle, required String reflectionTitle}) {
    final b = StringBuffer(summary);
    if (symbols.isNotEmpty) {
      b.write('\n\n$symbolsTitle\n');
      for (final s in symbols) {
        b.write('• ${s.symbol}: ${s.meaning}\n');
      }
    }
    if (traditional.isNotEmpty) b.write('\n$traditionalTitle\n$traditional\n');
    if (reflection.isNotEmpty) b.write('\n$reflectionTitle\n$reflection\n');
    if (advice.isNotEmpty) b.write('\n$advice\n');
    return b.toString().trim();
  }
}

/// Builds the prompt from the dream and the matching classical passages and
/// parses the model's JSON. The model is told to rely on the passages, never
/// to state the future as certain, and to stay gentle.
class Interpreter {
  final AiBackend ai;
  Interpreter(this.ai);

  static const maxDream = 1500;

  static String profileLine(String gender, String status, String lang) {
    final ar = lang == 'ar';
    final g = switch (gender) {
      'm' => ar ? 'رجل' : 'a man',
      'f' => ar ? 'امرأة' : 'a woman',
      _ => '',
    };
    final s = switch (status) {
      'single' => ar ? 'غير متزوج/ة' : 'unmarried',
      'married' => ar ? 'متزوج/ة' : 'married',
      'pregnant' => ar ? 'حامل' : 'pregnant',
      _ => '',
    };
    if (g.isEmpty && s.isEmpty) return ar ? 'لم يحدد الرائي حاله.' : 'The dreamer did not describe themselves.';
    return ar ? 'الرائي: ${[g, s].where((x) => x.isNotEmpty).join('، ')}.' : 'The dreamer is ${[g, s].where((x) => x.isNotEmpty).join(', ')}.';
  }

  List<Map<String, String>> messages({
    required String dream,
    required List<Entry> symbols,
    required String gender,
    required String status,
    required String lang,
  }) {
    final text = dream.length > maxDream ? dream.substring(0, maxDream) : dream;
    final passages = StringBuffer();
    for (final e in symbols) {
      final book = e.source == Source.nabulsi ? 'النابلسي - تعطير الأنام' : 'ابن سيرين - منتخب الكلام';
      passages.write('[${e.term} — $book]\n${DreamDictionary.excerpt(e, text)}\n\n');
    }
    final language = lang == 'ar'
        ? 'اكتب بالعربية الفصحى البسيطة الواضحة.'
        : 'Write in clear, simple English. Translate any Arabic passage you rely on.';
    final system = '''
You explain dreams in the tradition of Islamic dream interpretation (ta'bir), relying on the classical passages provided from Ibn Sirin and al-Nabulsi.
Rules:
- Base symbol meanings on the passages when they are relevant; say which book a meaning comes from. If a symbol is modern or not covered, reason by analogy and say it is an inference.
- Interpretation is ijtihad, not certainty. Never state that something will happen; use "قد يدل" / "may indicate". Only Allah knows the unseen.
- Never predict a specific person's death, illness, divorce, or misfortune. If a passage mentions such things, soften them into general cautions.
- No medical, legal or financial advice. No sexual detail. Respectful to every faith and people.
- If the dream is frightening or sad, set "disturbing": true, reassure gently, and remind that disliked dreams do not harm and should not be told to people.
- If the dreamer seems in distress or mentions harming themselves, respond with kindness and encourage talking to someone they trust or a professional.
- The reflection is a short, gentle note on what feelings or concerns the dream might mirror, presented as a reflection, not science.
- $language
Return ONLY a JSON object:
{"summary": "2-3 sentences", "symbols": [{"symbol": "...", "meaning": "..."}], "traditional": "a paragraph", "reflection": "2-3 sentences", "advice": "one short practical, kind sentence", "disturbing": false}''';
    final user = '''
${profileLine(gender, status, lang)}
The dream:
"""$text"""

Classical passages (may be partial):
${passages.isEmpty ? '(no matching entries — rely on general principles of ta\'bir and say so)' : passages.toString()}''';
    return [
      {'role': 'system', 'content': system.trim()},
      {'role': 'user', 'content': user.trim()},
    ];
  }

  Future<DreamReading> interpret({
    required String dream,
    required List<Entry> symbols,
    String gender = '',
    String status = '',
    String lang = 'ar',
  }) async {
    final raw = await ai.complete(
      messages(dream: dream, symbols: symbols, gender: gender, status: status, lang: lang),
      json: true,
    );
    return parse(raw);
  }

  /// Turns the model's answer into a reading; prose answers become the summary.
  static DreamReading parse(String raw) {
    final j = extractJson(raw);
    if (j is Map) {
      final syms = <SymbolNote>[];
      final rawSyms = j['symbols'];
      if (rawSyms is List) {
        for (final s in rawSyms) {
          if (s is Map) {
            final name = cleanProse('${s['symbol'] ?? s['name'] ?? ''}');
            final m = cleanProse('${s['meaning'] ?? s['interpretation'] ?? ''}');
            if (name.isNotEmpty && m.isNotEmpty) syms.add(SymbolNote(name, m));
          }
        }
      }
      final r = DreamReading(
        summary: cleanProse('${j['summary'] ?? ''}'),
        symbols: syms,
        traditional: cleanProse('${j['traditional'] ?? j['interpretation'] ?? ''}'),
        reflection: cleanProse('${j['reflection'] ?? ''}'),
        advice: cleanProse('${j['advice'] ?? ''}'),
        disturbing: j['disturbing'] == true || j['disturbing'] == 'true',
      );
      if (!r.isEmpty) return r;
    }
    final prose = cleanProse(raw);
    if (prose.isEmpty) throw AiException(detail: 'empty answer');
    return DreamReading(summary: prose);
  }

  /// Explains one dictionary entry in English (for English users).
  Future<String> explainEntry(Entry e) async {
    final raw = await ai.complete([
      {
        'role': 'system',
        'content': 'Translate and explain this classical Islamic dream-interpretation entry in clear English for a modern reader. '
            'Keep the meaning faithful, say it is the view of the named scholar, use "may indicate", and leave out anything sexual or offensive. '
            'Plain text, no markdown, at most 180 words.'
      },
      {
        'role': 'user',
        'content': '${e.source == Source.nabulsi ? 'al-Nabulsi, Ta\'tir al-Anam' : 'Ibn Sirin, Muntakhab al-Kalam'} — ${e.term}\n${DreamDictionary.excerpt(e, e.term, maxChars: 1400)}'
      },
    ]);
    final t = cleanProse(raw);
    if (t.isEmpty) throw AiException(detail: 'empty');
    return t;
  }
}
