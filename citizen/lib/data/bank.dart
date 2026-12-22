import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// One question of the German catalogue with its Arabic.
class Question {
  final String id, topic, text, arabic, why;
  final List<String> answers, arabicAnswers;
  final int right;
  const Question(this.id, this.topic, this.text, this.arabic, this.why, this.answers, this.arabicAnswers, this.right);

  bool get ofState => id.contains('-');
}

/// One question of the US civics test. It is asked aloud, so there are accepted answers and no options.
class Civic {
  final int number;
  final String group, text, arabic;
  final List<String> answers, arabicAnswers;

  /// The answers that are easiest to remember; as many as the question asks for.
  final List<int> easy;

  /// One of the 20 questions for people of 65 or more with 20 years of residence.
  final bool senior;

  /// 'own' depends on where you live, 'now' changes with elections, '' never changes.
  final String changing;
  const Civic(this.number, this.group, this.text, this.arabic, this.answers, this.arabicAnswers, this.easy, this.senior, this.changing);

  String get id => 'us-$number';
}

class Bank {
  final String stand;

  /// Code -> German name, Arabic name.
  final Map<String, (String, String)> states;
  final List<Question> questions;
  final List<Civic> civics;
  Bank(this.stand, this.states, this.questions, this.civics);

  late final general = [for (final q in questions) if (!q.ofState) q];
  List<Question> ofTopic(String topic) => [for (final q in questions) if (q.topic == topic) q];
}

const germanTopics = ['state', 'votes', 'rights', 'history', 'ddr', 'europe', 'life'];
const usGroups = ['a', 'h', 's'];

const topicNames = {
  'state': 'الدولة ونظام الحكم',
  'votes': 'الانتخابات والأحزاب',
  'rights': 'الحقوق والقانون',
  'history': 'النازية والحرب وما بعدها',
  'ddr': 'ألمانيا الشرقية والوحدة',
  'europe': 'أوروبا والجيران',
  'life': 'العائلة والعمل والحياة',
  'a': 'الحكومة والدستور والحقوق',
  'h': 'التاريخ الأمريكي',
  's': 'الرموز والعطلات',
};

/// Short enough for a passport stamp.
const stampNames = {
  'state': 'الدولة', 'votes': 'الانتخابات', 'rights': 'الحقوق', 'history': 'التاريخ', 'ddr': 'الوحدة', 'europe': 'أوروبا', 'life': 'الحياة', //
  'land': 'ولايتي', 'a': 'الحكومة', 'h': 'التاريخ', 's': 'الرموز',
};

Bank parseBank(String german, String american) {
  final d = jsonDecode(german) as Map<String, dynamic>, u = jsonDecode(american) as Map<String, dynamic>;
  List<String> strings(Object? l) => [for (final s in l! as List) s as String];
  return Bank(
    d['stand'] as String,
    {for (final e in (d['states'] as Map<String, dynamic>).entries) e.key: ((e.value as List)[0] as String, (e.value as List)[1] as String)},
    [
      for (final q in (d['questions'] as List).cast<Map<String, dynamic>>())
        Question(q['n'] as String, q['t'] as String, q['q'] as String, q['aq'] as String, q['w'] as String? ?? '', strings(q['a']), strings(q['aa']), q['r'] as int),
    ],
    [
      for (final q in (u['questions'] as List).cast<Map<String, dynamic>>())
        Civic(q['n'] as int, q['t'] as String, q['q'] as String, q['aq'] as String, strings(q['a']), strings(q['aa']), (q['e'] as List).cast<int>(), q['s'] == 1, q['d'] as String? ?? ''),
    ],
  );
}

Future<Bank> loadBank() async => parseBank(await rootBundle.loadString('assets/data/de.json'), await rootBundle.loadString('assets/data/us.json'));

/// The capitals never change, so the app can answer question 62.
const capitals = {
  'Alabama': 'Montgomery', 'Alaska': 'Juneau', 'Arizona': 'Phoenix', 'Arkansas': 'Little Rock', 'California': 'Sacramento', //
  'Colorado': 'Denver', 'Connecticut': 'Hartford', 'Delaware': 'Dover', 'Florida': 'Tallahassee', 'Georgia': 'Atlanta',
  'Hawaii': 'Honolulu', 'Idaho': 'Boise', 'Illinois': 'Springfield', 'Indiana': 'Indianapolis', 'Iowa': 'Des Moines',
  'Kansas': 'Topeka', 'Kentucky': 'Frankfort', 'Louisiana': 'Baton Rouge', 'Maine': 'Augusta', 'Maryland': 'Annapolis',
  'Massachusetts': 'Boston', 'Michigan': 'Lansing', 'Minnesota': 'Saint Paul', 'Mississippi': 'Jackson', 'Missouri': 'Jefferson City',
  'Montana': 'Helena', 'Nebraska': 'Lincoln', 'Nevada': 'Carson City', 'New Hampshire': 'Concord', 'New Jersey': 'Trenton',
  'New Mexico': 'Santa Fe', 'New York': 'Albany', 'North Carolina': 'Raleigh', 'North Dakota': 'Bismarck', 'Ohio': 'Columbus',
  'Oklahoma': 'Oklahoma City', 'Oregon': 'Salem', 'Pennsylvania': 'Harrisburg', 'Rhode Island': 'Providence', 'South Carolina': 'Columbia',
  'South Dakota': 'Pierre', 'Tennessee': 'Nashville', 'Texas': 'Austin', 'Utah': 'Salt Lake City', 'Vermont': 'Montpelier',
  'Virginia': 'Richmond', 'Washington': 'Olympia', 'West Virginia': 'Charleston', 'Wisconsin': 'Madison', 'Wyoming': 'Cheyenne',
};
