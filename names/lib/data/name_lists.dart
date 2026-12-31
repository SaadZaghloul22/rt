import '../core/arabic.dart';
import 'names.dart';

/// Ready-made lists people look for: by length, by meaning, and by who bore the name.
class NameList {
  final String id;
  final String ar;
  final String en;

  /// Whole words looked for in the meaning, already normalised.
  final Set<String> words;

  /// Names that are themselves the word, whatever their meaning text says ("ورد" is also Arabic for "it occurs").
  final Set<String> also;

  /// A hand-picked list instead of a rule.
  final List<String> picked;
  final int letters;
  const NameList(this.id, this.ar, this.en, {this.words = const {}, this.also = const {}, this.picked = const [], this.letters = 0});

  String title(String lang) => lang == 'ar' ? ar : en;

  List<NameEntry> of(NamesDb db, {String gender = ''}) {
    final base = picked.isNotEmpty ? db.named(picked) : db.names.where(_fits);
    return [
      for (final n in base)
        if ((gender != 'm' || n.isMale) && (gender != 'f' || n.isFemale)) n,
    ];
  }

  static final _word = RegExp('[ء-ي]+');

  bool _fits(NameEntry n) {
    if (letters > 0) return n.key.length == letters;
    // A modern name's text may mention a meaning only to say it is unconfirmed.
    if (n.isModern) return false;
    return words.contains(n.key) || also.contains(n.key) || _word.allMatches(n.nMeaning).any((m) => words.contains(m[0]));
  }
}

const nameLists = <NameList>[
  NameList('modern', 'خفيفة وعصرية', 'Short and modern', picked: [
    'ليان', 'جود', 'لين', 'تالا', 'لمار', 'جوري', 'سيلا', 'رند', 'ميرال', 'ليا', 'ديما', 'جنى', 'تالين', 'ميلا', 'لانا', 'إيلين', 'آيلا', 'دانة', 'غلا', 'ديم', //
    'رسيل', 'وتين', 'جوان', 'نايا', 'سدرة', 'ميس', 'رفيف', 'ليال', 'ماسة', 'لتين', 'سما', 'آدم', 'ريان', 'تيم', 'سيف', 'آسر', 'يزن', 'كنان', 'زين', 'جاد', //
    'ليث', 'أوس', 'تميم', 'يامن', 'قصي', 'أيهم', 'سند', 'زياد', 'راكان', 'غيث', 'كيان',
  ]),
  NameList('three', 'من ٣ حروف', 'Three letters', letters: 3),
  NameList('moon', 'معناها القمر', 'Meaning moon', words: {'القمر', 'قمر', 'الهلال', 'هلال', 'البدر', 'بدر'}),
  NameList('light', 'معناها النور', 'Meaning light', words: {'النور', 'نور', 'الضوء', 'ضوء', 'الضياء', 'ضياء', 'المضيءه', 'المضييه', 'المضيء', 'المشرقه'}, also: {'سنا', 'وهج'}),
  NameList('flowers', 'ورد وزهور', 'Flowers', words: {
    'الورد', 'الوردي', 'زهر', 'الزهر', 'زهره', 'الزهره', 'زهور', 'الزهور', 'ريحان', 'الريحان', 'الياسمين', 'ياسمين', //
  }, also: {'ورد', 'ورده'}),
  NameList('rain', 'مطر وسحاب', 'Rain and clouds', words: {'المطر', 'مطر', 'السحاب', 'الغيث', 'الندي'}, also: {'غيث', 'غيم', 'ندي'}),
  NameList('gazelle', 'معناها الغزال', 'Meaning gazelle', words: {'الظبي', 'الظباء', 'ظبي', 'ظبيه', 'الظبيه', 'الغزال', 'غزال', 'الغزاله'}, also: {'ريم', 'غزاله'}),
  NameList('lion', 'معناها الأسد', 'Meaning lion', words: {'الاسد', 'اسد'}),
  NameList('jewels', 'لؤلؤ وجواهر', 'Pearls and jewels', words: {
    'اللولو', 'لولو', 'لولوه', 'اللولوه', 'الذهب', 'الفضه', 'الماس', 'الجوهر', 'الجواهر', 'جوهره', //
  }, also: {'ذهب', 'زمرد', 'ياقوت'}),
  NameList('prophets', 'أسماء الأنبياء', 'Prophets', picked: [
    'محمد', 'آدم', 'نوح', 'إدريس', 'هود', 'صالح', 'إبراهيم', 'لوط', 'إسماعيل', 'إسحاق', 'يعقوب', 'يوسف', 'شعيب', 'أيوب', 'موسى', 'هارون', 'داود', 'سليمان', //
    'إلياس', 'اليسع', 'يونس', 'زكريا', 'يحيى', 'عيسى',
  ]),
  NameList('companions', 'الصحابة والصحابيات', 'The Prophet’s companions', picked: [
    'عمر', 'عثمان', 'علي', 'طلحة', 'الزبير', 'سعد', 'سعيد', 'حمزة', 'بلال', 'مصعب', 'خالد', 'معاذ', 'أنس', 'حذيفة', 'سلمان', 'أسامة', 'عمار', 'جعفر', 'عباس', //
    'حسن', 'حسين', 'زيد', 'خبيب', 'مقداد', 'صهيب', 'جابر', 'عبدالله', 'عبدالرحمن', 'خديجة', 'عائشة', 'فاطمة', 'حفصة', 'زينب', 'رقية', 'أسماء', 'سمية', //
    'صفية', 'جويرية', 'ميمونة', 'سودة', 'خولة', 'نسيبة', 'أروى',
  ]),
];

/// Why a name was put next to another one.
enum PairReason { rhyme, rhythm, letter, root }

class NamePair {
  final NameEntry name;
  final int score;
  final List<PairReason> reasons;
  const NamePair(this.name, this.score, this.reasons);
}

const _long = {'ا', 'و', 'ي'};

/// The rhythm of a name: long vowels as they are, every other letter alike ("زياد" and "كيان" move the same way).
String rhythmOf(String key) => key.split('').map((c) => _long.contains(c) ? c : '.').join();

String _tail(String key, int n) => key.length <= n ? key : key.substring(key.length - n);

/// Names that sit well beside [other] for a brother or sister, best first, by sound and spelling only.
List<NamePair> pairsFor(NamesDb db, String other, {String gender = '', int limit = 40}) {
  final k = Ar.nameKey(other);
  if (k.length < 2) return const [];
  final known = db.find(other);
  final rhythm = rhythmOf(k);
  final tail2 = _tail(k, 2);
  final root = known?.root.trim() ?? '';
  final out = <NamePair>[];
  for (final n in db.names) {
    if (n.key == k || n.key.length < 2) continue;
    if (gender == 'm' && !n.isMale || gender == 'f' && !n.isFemale) continue;
    final reasons = <PairReason>[];
    var score = 0;
    if (_tail(n.key, 2) == tail2) {
      reasons.add(PairReason.rhyme);
      score += 40;
    } else if (_tail(n.key, 1) == _tail(k, 1)) {
      score += 8;
    }
    if (n.key.length > 2 && rhythmOf(n.key) == rhythm && rhythm.contains(RegExp('[اوي]'))) {
      reasons.add(PairReason.rhythm);
      score += 34;
    } else if (n.key.length == k.length) {
      score += 6;
    }
    if (n.key[0] == k[0]) {
      reasons.add(PairReason.letter);
      score += 20;
    }
    if (root.isNotEmpty && n.root.trim() == root) {
      reasons.add(PairReason.root);
      score += 24;
    }
    if (reasons.isEmpty) continue;
    // Known, short names read better in a list than rare ones.
    if (n.famousAr.isNotEmpty) score += 2;
    if (n.key.length > 6) score -= 10;
    out.add(NamePair(n, score, reasons));
  }
  out.sort((a, b) => b.score != a.score ? b.score.compareTo(a.score) : a.name.key.compareTo(b.name.key));
  return out.length > limit ? out.sublist(0, limit) : out;
}
