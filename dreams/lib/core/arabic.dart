/// Arabic text helpers for search: normalisation that keeps one character per
/// character (so match positions in normalised text are positions in the shown
/// text), light prefix/suffix stripping, stop words and a synonym map from
/// everyday words to the classical headwords of the dictionaries.
class Ar {
  Ar._();

  static final _diacritics = RegExp('[ً-ْٰـ]');
  static final _split = RegExp(r'[^ء-يa-z0-9]+');
  static const _map = {
    'أ': 'ا',
    'إ': 'ا',
    'آ': 'ا',
    'ٱ': 'ا',
    'ة': 'ه',
    'ى': 'ي',
    'ؤ': 'و',
    'ئ': 'ي',
  };

  /// Removes diacritics and unifies letter forms. Dictionary text is stored
  /// without diacritics, so for it the result has the same length as the input.
  static String norm(String s) {
    final t = s.replaceAll(_diacritics, '').toLowerCase();
    final b = StringBuffer();
    for (final r in t.runes) {
      final ch = String.fromCharCode(r);
      b.write(_map[ch] ?? ch);
    }
    return b.toString();
  }

  /// Normalised words of [s].
  static List<String> words(String s) => norm(s).split(_split).where((w) => w.isNotEmpty).toList();

  static const _prefixes = ['وال', 'فال', 'بال', 'كال', 'لل', 'ال'];

  /// The headword form of a normalised word: without the article and its
  /// attached particles ("والثعبان" → "ثعبان").
  static String key(String w) {
    for (final p in _prefixes) {
      if (w.startsWith(p) && w.length - p.length >= 2) return w.substring(p.length);
    }
    return w;
  }

  static const _suffixes = ['ات', 'ون', 'ين', 'ها', 'هم', 'كم', 'نا', 'ني', 'ه', 'ي', 'ا', 'ك'];

  /// Candidate headwords for a word written in a dream ("بثعبانها", "اسناني").
  static List<String> variants(String w) {
    final out = <String>{};
    void add(String s) {
      if (s.length >= 2) out.add(s);
    }

    final bases = <String>{w, key(w)};
    if ((w.startsWith('و') || w.startsWith('ف') || w.startsWith('ب') || w.startsWith('ل')) && w.length > 3) {
      bases.add(w.substring(1));
      bases.add(key(w.substring(1)));
    }
    for (final b in bases) {
      add(b);
      for (final s in _suffixes) {
        if (b.endsWith(s) && b.length - s.length >= 2) add(b.substring(0, b.length - s.length));
      }
      if (b.endsWith('ه') && b.length > 2) add(b.substring(0, b.length - 1));
      if (!b.endsWith('ه')) add('$bه');
    }
    final syn = <String>{};
    for (final v in out) {
      syn.addAll(synonyms[v] ?? const []);
    }
    return [...out, ...syn];
  }

  /// Function words and dream-telling verbs that never name a symbol.
  static const stop = {
    'في', 'من', 'علي', 'الي', 'عن', 'مع', 'ان', 'انا', 'اني', 'انني', 'كان', 'كانت', 'كنت', 'وكنت', 'وانا',
    'هو', 'هي', 'هم', 'هذا', 'هذه', 'ذلك', 'تلك', 'التي', 'الذي', 'اللذين', 'ثم', 'لكن', 'لما', 'بعد', 'قبل', 'عند',
    'كل', 'بعض', 'شي', 'شيء', 'حلمت', 'رايت', 'شفت', 'اشوف', 'رايته', 'رايتها', 'حلم', 'الحلم', 'حلمي', 'منام',
    'المنام', 'منامي', 'نومي', 'نمت', 'فجاه', 'وبعدين', 'بعدين', 'وكان', 'يوم', 'ليله', 'امس', 'لي', 'له', 'لها',
    'معي', 'ما', 'لا', 'لم', 'لن', 'قد', 'كيف', 'ليه', 'لماذا', 'اين', 'وين', 'جدا', 'كثير', 'كتير', 'شخص', 'احد',
    'واحد', 'واحده', 'يعني', 'اللي', 'ده', 'دي', 'دا', 'هاد', 'هذي', 'وهو', 'وهي', 'فيه', 'فيها', 'منه',
    'منها', 'عليه', 'عليها', 'اليه', 'اليها', 'قال', 'قالت', 'يقول', 'تقول', 'وقال', 'اصبح', 'صار', 'صارت', 'جاء',
    'جات', 'اتي', 'كمان', 'ايضا', 'او', 'ام', 'اذا', 'لو', 'حتي', 'حين', 'بين', 'تحت', 'فوق', 'امام', 'وراء', 'هناك',
    'هنا', 'الان', 'دلوقتي', 'مره', 'مرات', 'نفسي', 'نفس', 'عندي', 'عنده', 'عندها', 'وانه', 'انه', 'انها', 'بان',
    'ولا', 'الا', 'غير', 'مثل', 'زي', 'شبه', 'كبير', 'صغير', 'كبيره', 'صغيره', 'the', 'a', 'an', 'and', 'of', 'in',
    'i', 'my', 'was', 'dream', 'dreamed', 'dreamt', 'saw',
  };

  /// Everyday or modern words → headwords used by Ibn Sirin and al-Nabulsi.
  static const synonyms = <String, List<String>>{
    'ميت': ['موت'],
    'اموات': ['موت'],
    'مات': ['موت'],
    'ماتت': ['موت'],
    'يموت': ['موت'],
    'متوفي': ['موت'],
    'قط': ['سنور', 'قط'],
    'قطه': ['سنور', 'قط'],
    'قطط': ['سنور', 'قط'],
    'هره': ['سنور'],
    'بسه': ['سنور'],
    'فار': ['فاره'],
    'فيران': ['فاره'],
    'حصان': ['خيل'],
    'فرس': ['خيل'],
    'خيول': ['خيل'],
    'دجاج': ['دجاجه'],
    'فراخ': ['دجاجه'],
    'نجوم': ['نجم', 'كوكب'],
    'نجمه': ['نجم', 'كوكب'],
    'كواكب': ['كوكب'],
    'فلوس': ['دراهم', 'دينار'],
    'نقود': ['دراهم', 'دينار'],
    'مال': ['دراهم', 'دينار'],
    'اموال': ['دراهم', 'دينار'],
    'حامل': ['حبل'],
    'حمل': ['حبل', 'حمل'],
    'زوجي': ['زواج'],
    'زوجتي': ['زواج'],
    'تزوجت': ['زواج'],
    'اتجوزت': ['زواج'],
    'جواز': ['زواج'],
    'ثياب': ['ثوب'],
    'ملابس': ['ثوب'],
    'هدوم': ['ثوب'],
    'فستان': ['ثوب'],
    'عيون': ['عين'],
    'اسنان': ['سن', 'ضرس'],
    'سنان': ['سن'],
    'ضروس': ['ضرس'],
    'ضرسي': ['ضرس'],
    'افعي': ['حيه', 'ثعبان'],
    'حنش': ['حيه', 'ثعبان'],
    'ثعابين': ['ثعبان', 'حيه'],
    'حيات': ['حيه'],
    'منزل': ['بيت', 'دار'],
    'شقه': ['بيت', 'دار'],
    'عريس': ['عرس', 'عروس'],
    'عروسه': ['عروس', 'عرس'],
    'فرح': ['عرس'],
    'امطار': ['مطر'],
    'بكيت': ['بكاء'],
    'ابكي': ['بكاء'],
    'يبكي': ['بكاء'],
    'طرت': ['طيران'],
    'اطير': ['طيران'],
    'يطير': ['طيران'],
    'طاير': ['طير', 'طيران'],
    'عصافير': ['عصفور'],
    'سمكه': ['سمك'],
    'اسماك': ['سمك'],
    'شعري': ['شعر'],
    'دموع': ['بكاء'],
    'مولود': ['ولد', 'ولاده'],
    'طفله': ['طفل'],
    'اطفال': ['طفل'],
    'رضيع': ['طفل'],
    'مصحف': ['مصحف', 'قران'],
    'قران': ['قران'],
    'صليت': ['صلاه'],
    'اصلي': ['صلاه'],
    'حجيت': ['حج'],
    'عمره': ['حج'],
    'مكه': ['كعبه'],
    'خواتم': ['خاتم'],
    'دهب': ['ذهب'],
    'جبال': ['جبل'],
    'بحار': ['بحر'],
    'نهر': ['نهر', 'بحر'],
    'سفينه': ['سفينه'],
    'مركب': ['سفينه', 'مركب'],
    'طريقي': ['طريق'],
    'مفاتيح': ['مفتاح'],
    'ابواب': ['باب'],
    'كلاب': ['كلب'],
    'ثعلب': ['ثعلب'],
    'نحله': ['نحل'],
    'نمله': ['نمل'],
    'عقارب': ['عقرب'],
    'صرصار': ['خنفساء'],
    'دم': ['دم'],
    'دماء': ['دم'],
    'نار': ['نار'],
    'حريق': ['نار', 'حريق'],
    'غرق': ['غرق', 'بحر'],
    'غرقت': ['غرق', 'بحر'],
    'سقوط': ['سقوط'],
    'وقعت': ['سقوط'],
    'وقع': ['سقوط'],
  };
}
