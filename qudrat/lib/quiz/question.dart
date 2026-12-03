/// One multiple-choice question.
class Question {
  final String section;
  final String kind;
  final String text;
  final List<String> options;
  final int answer;
  final String explanation;

  /// Quantitative comparison: options are the four fixed choices, never shuffled.
  final bool comparison;

  /// Optional second line shown in a box (the two quantities, a list of numbers…).
  final String? figure;

  const Question({
    required this.section,
    required this.kind,
    required this.text,
    required this.options,
    required this.answer,
    required this.explanation,
    this.comparison = false,
    this.figure,
  });

  String get correct => options[answer];

  Map<String, dynamic> toJson() => {
        's': section,
        'k': kind,
        't': text,
        'o': options,
        'a': answer,
        'e': explanation,
        'c': comparison,
        if (figure != null) 'f': figure,
      };

  factory Question.fromJson(Map<String, dynamic> j) => Question(
        section: j['s'] as String,
        kind: j['k'] as String,
        text: j['t'] as String,
        options: [for (final o in j['o'] as List) o as String],
        answer: (j['a'] as num).toInt(),
        explanation: j['e'] as String,
        comparison: j['c'] == true,
        figure: j['f'] as String?,
      );
}
