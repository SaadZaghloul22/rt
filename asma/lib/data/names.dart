import 'dart:convert';

import 'package:flutter/services.dart';

const appLangs = ['ar', 'en', 'ur', 'id', 'tr', 'fr'];

/// One of the 99 names, with its meaning and a short explanation in each app language.
class Name {
  const Name({required this.n, required this.ar, required this.lat, required this.meanings, required this.notes});

  /// 1 … 99, in the order of al-Tirmidhi's list.
  final int n;

  /// Arabic with vowel marks.
  final String ar;

  /// Latin transliteration.
  final String lat;
  final Map<String, String> meanings;
  final Map<String, String> notes;

  String meaning(String lang) => meanings[lang] ?? meanings['en']!;
  String note(String lang) => notes[lang] ?? notes['en']!;

  /// Arabic without vowel marks.
  String get plain => stripMarks(ar);

  static Name fromJson(Map<String, dynamic> j) => Name(
        n: j['n'] as int,
        ar: j['ar'] as String,
        lat: j['lat'] as String,
        meanings: Map<String, String>.from(j['m'] as Map),
        notes: Map<String, String>.from(j['d'] as Map),
      );
}

List<Name> parseNames(String json) {
  final j = jsonDecode(json) as Map<String, dynamic>;
  return [for (final x in j['names'] as List) Name.fromJson(x as Map<String, dynamic>)];
}

Future<List<Name>> loadNames() async => parseNames(await rootBundle.loadString('assets/data/names.json'));

/// Removes Arabic vowel marks and tatweel.
String stripMarks(String s) => s.replaceAll(RegExp('[ً-ٰٟـۡ]'), '');

/// Lower-case, no marks, one form for alef/yaa/taa marbuta, no apostrophes or hyphens, so
/// "الرحيم", "الرَّحِيم", "رحيم", "ar-rahim" and "Ar Rahim" all match.
String normalize(String s) {
  var t = stripMarks(s.toLowerCase());
  t = t
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll(RegExp("['’ʿʾ`\\-\\s]"), '');
  // Turkish dotless/dotted i and common accents, so "esmaul" finds "esmaül".
  const from = 'ıİçğöşüâîûéèêàôœ';
  const to = 'iicgosuaiueeeaoo';
  final b = StringBuffer();
  for (final ch in t.split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString();
}

/// Names matching [query] in Arabic, transliteration, number or the meaning in [lang].
List<Name> search(List<Name> all, String query, String lang) {
  final q = normalize(query.trim());
  if (q.isEmpty) return all;
  final noAl = q.startsWith('ال') ? q.substring(2) : q;
  return [
    for (final x in all)
      if ('${x.n}' == query.trim() ||
          normalize(x.ar).contains(noAl) ||
          normalize(x.lat).contains(q) ||
          normalize(x.meaning(lang)).contains(q) ||
          (lang != 'en' && normalize(x.meaning('en')).contains(q)))
        x,
  ];
}

/// The same name for everyone on a given day; a new one each day, cycling through all 99.
int nameOfDayIndex(DateTime day) {
  final d = DateTime.utc(day.year, day.month, day.day);
  return (d.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay) % 99;
}
