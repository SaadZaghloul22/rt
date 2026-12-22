/// Rough reading help across alphabets. It is a guide for the tongue, not a transcription.
library;

/// Writes Arabic given in Latin letters ("haleeb") with Bengali or Hindi letters.
String fromLatin(String text, String lang) {
  final t = lang == 'bn' ? _bengali : _hindi;
  final out = StringBuffer();
  final s = text.toLowerCase();
  var i = 0;
  var afterConsonant = false;
  while (i < s.length) {
    String? hit;
    for (final n in const [2, 1]) {
      if (i + n <= s.length && (t.vowels.containsKey(s.substring(i, i + n)) || t.consonants.containsKey(s.substring(i, i + n)))) {
        hit = s.substring(i, i + n);
        break;
      }
    }
    if (hit == null) {
      // Apostrophes mark sounds these alphabets lack; everything else is kept.
      if (s[i] != "'") out.write(s[i] == '-' ? '-' : s[i]);
      if (s[i] != "'") afterConsonant = false;
      i++;
      continue;
    }
    final v = t.vowels[hit];
    if (v != null) {
      final end = i + hit.length >= s.length || !RegExp('[a-z\']').hasMatch(s[i + hit.length]);
      final key = hit == 'a' && end ? 'aa' : hit;
      out.write(afterConsonant ? t.vowels[key]!.$2 : t.vowels[key]!.$1);
      afterConsonant = false;
    } else {
      if (afterConsonant) out.write(t.join);
      out.write(t.consonants[hit]);
      afterConsonant = true;
    }
    i += hit.length;
  }
  return out.toString();
}

class _Letters {
  /// On its own, and after a consonant.
  final Map<String, (String, String)> vowels;
  final Map<String, String> consonants;
  final String join;
  const _Letters(this.vowels, this.consonants, this.join);
}

const _bengali = _Letters({
  'aa': ('আ', 'া'), 'ee': ('ঈ', 'ী'), 'oo': ('ঊ', 'ূ'), 'ay': ('আই', 'াই'), 'aw': ('আও', 'াও'), //
  'a': ('আ', 'া'), 'i': ('ই', 'ি'), 'u': ('উ', 'ু'), 'e': ('এ', 'ে'), 'o': ('ও', 'ো'),
}, {
  'sh': 'শ', 'kh': 'খ', 'gh': 'গ', 'th': 'থ', 'dh': 'দ', 'b': 'ব', 't': 'ত', 'j': 'জ', 'h': 'হ', 'd': 'দ', 'r': 'র', 'z': 'য', 's': 'স', 'f': 'ফ', 'q': 'ক', 'k': 'ক', 'l': 'ল', //
  'm': 'ম', 'n': 'ন', 'w': 'ও', 'y': 'য়', 'g': 'গ', 'p': 'প',
}, '্');

const _hindi = _Letters({
  'aa': ('आ', 'ा'), 'ee': ('ई', 'ी'), 'oo': ('ऊ', 'ू'), 'ay': ('ऐ', 'ै'), 'aw': ('औ', 'ौ'), //
  'a': ('अ', ''), 'i': ('इ', 'ि'), 'u': ('उ', 'ु'), 'e': ('ए', 'े'), 'o': ('ओ', 'ो'),
}, {
  'sh': 'श', 'kh': 'ख़', 'gh': 'ग़', 'th': 'थ', 'dh': 'ज़', 'b': 'ब', 't': 'त', 'j': 'ज', 'h': 'ह', 'd': 'द', 'r': 'र', 'z': 'ज़', 's': 'स', 'f': 'फ़', 'q': 'क़', 'k': 'क', 'l': 'ल', //
  'm': 'म', 'n': 'न', 'w': 'व', 'y': 'य', 'g': 'ग', 'p': 'प',
}, '्');

/// Writes another language with Arabic letters; null where the spelling says too little (English) or needs no help (Urdu).
String? toArabic(String text, String lang) => switch (lang) {
      'id' || 'fil' => _latin(text, lang),
      'hi' => _indic(text, _devanagariToArabic),
      'bn' => _indic(text, _bengaliToArabic),
      _ => null,
    };

String _latin(String text, String lang) {
  const two = {'ng': 'نغ', 'ny': 'ني', 'sy': 'ش', 'kh': 'خ', 'ts': 'تس', 'sh': 'ش', 'ai': 'اي', 'au': 'او', 'aa': 'اا', 'll': 'لّ', 'ay': 'اي', 'oy': 'وي'};
  const one = {
    'a': 'ا', 'b': 'ب', 'c': 'ك', 'd': 'د', 'e': 'ي', 'f': 'ف', 'g': 'غ', 'h': 'ه', 'i': 'ي', 'j': 'ج', 'k': 'ك', 'l': 'ل', 'm': 'م', 'n': 'ن', 'o': 'و', 'p': 'ب', 'q': 'ك', //
    'r': 'ر', 's': 'س', 't': 'ت', 'u': 'و', 'v': 'ف', 'w': 'و', 'x': 'كس', 'y': 'ي', 'z': 'ز', '?': '؟', ',': '،',
  };
  final s = text.toLowerCase();
  final out = StringBuffer();
  for (var i = 0; i < s.length;) {
    final start = i == 0 || !RegExp('[a-z]').hasMatch(s[i - 1]);
    if (start && 'eiou'.contains(s[i])) out.write('ا');
    final pair = i + 2 <= s.length ? s.substring(i, i + 2) : '';
    if (lang == 'id' && s[i] == 'c') {
      out.write('تش');
      i++;
    } else if (lang == 'id' && s[i] == 'e' && !start && i + 1 < s.length && RegExp('[a-z]').hasMatch(s[i + 1])) {
      // The usual Indonesian e is a short sound that Arabic does not write.
      i++;
    } else if (two.containsKey(pair)) {
      out.write(two[pair]);
      i += 2;
    } else {
      out.write(one[s[i]] ?? s[i]);
      i++;
    }
  }
  return out.toString();
}

const _devanagariToArabic = {
  'क': 'ك', 'ख': 'كه', 'ग': 'غ', 'घ': 'غه', 'ङ': 'ن', 'च': 'تش', 'छ': 'تشه', 'ज': 'ج', 'झ': 'جه', 'ञ': 'ن', 'ट': 'ت', 'ठ': 'ته', 'ड': 'د', 'ढ': 'ده', 'ण': 'ن', 'त': 'ت', 'थ': 'ته', //
  'द': 'د', 'ध': 'ده', 'न': 'ن', 'प': 'ب', 'फ': 'ف', 'ब': 'ب', 'भ': 'به', 'म': 'م', 'य': 'ي', 'र': 'ر', 'ल': 'ل', 'व': 'و', 'श': 'ش', 'ष': 'ش', 'स': 'س', 'ह': 'ه', //
  'क़': 'ق', 'ख़': 'خ', 'ग़': 'غ', 'ज़': 'ز', 'ड़': 'ر', 'ढ़': 'ره', 'फ़': 'ف', 'य़': 'ي', //
  'अ': 'ا', 'आ': 'آ', 'इ': 'إي', 'ई': 'إي', 'उ': 'أو', 'ऊ': 'أو', 'ए': 'إي', 'ऐ': 'أي', 'ओ': 'أو', 'औ': 'أو', //
  'ा': 'ا', 'ि': 'ي', 'ी': 'ي', 'ु': 'و', 'ू': 'و', 'े': 'ي', 'ै': 'ي', 'ो': 'و', 'ौ': 'و', 'ॉ': 'و', 'ऑ': 'أو', 'ॅ': '', 'ृ': 'ري', //
  'ं': 'ن', 'ँ': 'ن', 'ः': '', '्': '', '़': '', '।': '.', '?': '؟', ',': '،',
};

const _bengaliToArabic = {
  'ক': 'ك', 'খ': 'كه', 'গ': 'غ', 'ঘ': 'غه', 'ঙ': 'نغ', 'চ': 'تش', 'ছ': 'تشه', 'জ': 'ج', 'ঝ': 'جه', 'ঞ': 'ن', 'ট': 'ت', 'ঠ': 'ته', 'ড': 'د', 'ঢ': 'ده', 'ণ': 'ن', 'ত': 'ت', 'থ': 'ته', //
  'দ': 'د', 'ধ': 'ده', 'ন': 'ن', 'প': 'ب', 'ফ': 'ف', 'ব': 'ب', 'ভ': 'به', 'ম': 'م', 'য': 'ج', 'র': 'ر', 'ল': 'ل', 'শ': 'ش', 'ষ': 'ش', 'স': 'س', 'হ': 'ه', //
  'ড়': 'ر', 'ঢ়': 'ره', 'য়': 'ي', 'ৎ': 'ت', //
  'অ': 'أو', 'আ': 'آ', 'ই': 'إي', 'ঈ': 'إي', 'উ': 'أو', 'ঊ': 'أو', 'এ': 'إي', 'ঐ': 'أوي', 'ও': 'أو', 'ঔ': 'أو', //
  'া': 'ا', 'ি': 'ي', 'ী': 'ي', 'ু': 'و', 'ূ': 'و', 'ে': 'ي', 'ৈ': 'وي', 'ো': 'و', 'ৌ': 'وو', 'ৃ': 'ري', //
  'ং': 'نغ', 'ঁ': 'ن', 'ঃ': '', '্': '', '়': '', '।': '.', '?': '؟', ',': '،',
};

String _indic(String text, Map<String, String> table) {
  final out = StringBuffer();
  for (var i = 0; i < text.length;) {
    // A letter with its dot comes first.
    final pair = i + 2 <= text.length ? text.substring(i, i + 2) : '';
    if (table.containsKey(pair)) {
      out.write(table[pair]);
      i += 2;
    } else {
      out.write(table[text[i]] ?? text[i]);
      i++;
    }
  }
  return out.toString();
}
