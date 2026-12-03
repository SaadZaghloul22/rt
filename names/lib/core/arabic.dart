/// Arabic normalisation for search (one character in, one character out).
class Ar {
  Ar._();
  static final _diacritics = RegExp('[ً-ْٰـ]');
  static const _map = {'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا', 'ة': 'ه', 'ى': 'ي', 'ؤ': 'و', 'ئ': 'ي'};

  static String norm(String s) {
    final t = s.replaceAll(_diacritics, '').toLowerCase();
    final b = StringBuffer();
    for (final r in t.runes) {
      final ch = String.fromCharCode(r);
      b.write(_map[ch] ?? ch);
    }
    return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Name key: normalised, without spaces and the article ("عبد الله" = "عبدالله", "العنود" ≈ "عنود").
  static String nameKey(String s) {
    var t = norm(s).replaceAll(' ', '');
    if (t.startsWith('ال') && t.length > 4) t = t.substring(2);
    return t;
  }

  static bool isArabic(String s) => RegExp('[ء-ي]').hasMatch(s);

  /// First letter used for the alphabetical index (hamza forms → ا).
  static String letter(String name) {
    final k = nameKey(name);
    return k.isEmpty ? '' : k[0];
  }

  static const alphabet = [
    'ا', 'ب', 'ت', 'ث', 'ج', 'ح', 'خ', 'د', 'ذ', 'ر', 'ز', 'س', 'ش', 'ص', 'ض', 'ط', 'ظ', 'ع', 'غ', 'ف', 'ق', 'ك', 'ل',
    'م', 'ن', 'ه', 'و', 'ي',
  ];
}
