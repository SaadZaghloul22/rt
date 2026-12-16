import 'dart:math';

import 'frac.dart';
import 'question.dart';
import 'tahsili_bank.dart';

/// Sections of the quantitative test.
const sections = ['arith', 'algebra', 'geometry', 'stats', 'compare'];

/// Generator ids per section.
const kinds = <String, List<String>>{
  'arith': ['percentOf', 'percentChange', 'discount', 'profit', 'fractions', 'orderOps', 'missingAvg', 'ratio', 'work', 'speed', 'powers', 'roots', 'clock', 'remainder'],
  'algebra': ['linear', 'system', 'evaluate', 'arithSeq', 'geoSeq', 'percentEq', 'ages', 'consecutive'],
  'geometry': ['rectangle', 'circle', 'triangle', 'isosceles', 'pythagoras', 'squareDiag', 'cube', 'triangleArea', 'polygon'],
  'stats': ['median', 'mode', 'probability', 'range', 'mean', 'dataTable'],
  'compare': ['cmpFraction', 'cmpPercent', 'cmpPowers', 'cmpVariable', 'cmpRoots', 'cmpAverages'],
  't_math': ['tMath'],
  't_phys': ['tPhys'],
  't_chem': ['tChem'],
  't_bio': ['tBio'],
};

/// Subjects of the Tahsili (achievement) test, served from a reviewed bank.
const tahSections = ['t_math', 't_phys', 't_chem', 't_bio'];

/// Kinds of the quantitative (Qudrat) part only.
List<String> get qudratKinds => [for (final s in sections) ...kinds[s]!];

/// Kinds of the Tahsili part only.
List<String> get tahsiliKinds => [for (final s in tahSections) ...kinds[s]!];

String sectionOf(String kind) => kinds.entries.firstWhere((e) => e.value.contains(kind)).key;

const comparisonOptions = {
  'ar': ['القيمة الأولى أكبر', 'القيمة الثانية أكبر', 'القيمتان متساويتان', 'المعطيات غير كافية'],
  'en': ['Quantity A is greater', 'Quantity B is greater', 'The two are equal', 'Cannot be determined'],
};

/// Builds questions with numbers chosen so that every answer is exact.
class Gen {
  final Random r;
  final String lang;
  Gen(this.r, this.lang);

  bool get en => lang == 'en';
  String l(String ar, String english) => en ? english : ar;
  String get x => en ? 'x' : 'س';
  String get y => en ? 'y' : 'ص';
  String get sep => en ? ', ' : '، ';
  String get qm => en ? '?' : '؟';

  int i(int a, int b) => a + r.nextInt(b - a + 1);
  T pick<T>(List<T> xs) => xs[r.nextInt(xs.length)];

  static String n(num v) {
    if (v is int || v == v.roundToDouble()) return '${v.round()}';
    var s = v.toStringAsFixed(2);
    s = s.replaceFirst(RegExp(r'0+$'), '');
    return s.endsWith('.') ? s.substring(0, s.length - 1) : s;
  }

  static String fr(Frac f) => f.d == 1 ? '${f.n}' : '${f.n}/${f.d}';
  static String signed(int v) => v < 0 ? '− ${-v}' : '+ $v';

  Question mcq(String kind, String text, String correct, List<String> wrong, String explanation, {String? figure}) {
    final opts = <String>[correct];
    for (final w in wrong) {
      if (opts.length == 4) break;
      if (!opts.contains(w)) opts.add(w);
    }
    // Fallback fillers keep four distinct options even when distractors collide.
    final m = RegExp(r'^(-?\d+(?:\.\d+)?)(.*)$').firstMatch(correct);
    final base = m == null ? null : num.parse(m.group(1)!);
    final suffix = m?.group(2) ?? '';
    var k = 1;
    while (opts.length < 4 && k < 50) {
      final step = base == null ? k : max(1, (base.abs() / 10).round()) * ((k + 1) ~/ 2) * (k.isEven ? -1 : 1);
      final f = base != null ? '${n(base + step)}$suffix' : '$correct${'′' * k}';
      if (!opts.contains(f)) opts.add(f);
      k++;
    }
    opts.shuffle(r);
    return Question(
      section: sectionOf(kind),
      kind: kind,
      text: text,
      options: opts,
      answer: opts.indexOf(correct),
      explanation: explanation,
      figure: figure,
    );
  }

  /// A Tahsili question from the bank, with its options shuffled.
  Question tahsili(String kind) {
    final e = pick(tahsiliBank[kind]!);
    final o = en ? 6 : 0;
    final correct = e[o + 1];
    final opts = [correct, e[o + 2], e[o + 3], e[o + 4]]..shuffle(r);
    return Question(
      section: sectionOf(kind),
      kind: kind,
      text: e[o],
      options: opts,
      answer: opts.indexOf(correct),
      explanation: l('الإجابة: $correct. ${e[o + 5]}', 'Answer: $correct. ${e[o + 5]}'),
    );
  }

  /// 0: A greater, 1: B greater, 2: equal, 3: cannot be determined.
  Question cmp(String kind, String text, String a, String b, int answer, String explanation) => Question(
        section: 'compare',
        kind: kind,
        text: text,
        options: comparisonOptions[en ? 'en' : 'ar']!,
        answer: answer,
        explanation: explanation,
        comparison: true,
        figure: '${l('القيمة الأولى', 'Quantity A')}: $a\n${l('القيمة الثانية', 'Quantity B')}: $b',
      );

  static int order(num a, num b) => a > b ? 0 : (a < b ? 1 : 2);
  static int orderF(Frac a, Frac b) => a > b ? 0 : (a < b ? 1 : 2);

  Question make(String kind) => switch (kind) {
        'tMath' || 'tPhys' || 'tChem' || 'tBio' => tahsili(kind),
        'percentOf' => percentOf(),
        'percentChange' => percentChange(),
        'discount' => discount(),
        'fractions' => fractions(),
        'orderOps' => orderOps(),
        'missingAvg' => missingAvg(),
        'ratio' => ratio(),
        'work' => work(),
        'speed' => speed(),
        'powers' => powers(),
        'roots' => roots(),
        'linear' => linear(),
        'system' => system(),
        'evaluate' => evaluate(),
        'arithSeq' => arithSeq(),
        'geoSeq' => geoSeq(),
        'percentEq' => percentEq(),
        'rectangle' => rectangle(),
        'circle' => circle(),
        'triangle' => triangle(),
        'isosceles' => isosceles(),
        'pythagoras' => pythagoras(),
        'squareDiag' => squareDiag(),
        'cube' => cube(),
        'median' => median(),
        'mode' => mode(),
        'probability' => probability(),
        'range' => range(),
        'mean' => mean(),
        'cmpFraction' => cmpFraction(),
        'cmpPercent' => cmpPercent(),
        'cmpPowers' => cmpPowers(),
        'cmpVariable' => cmpVariable(),
        'cmpRoots' => cmpRoots(),
        'profit' => profit(),
        'clock' => clock(),
        'remainder' => remainder(),
        'ages' => ages(),
        'consecutive' => consecutive(),
        'triangleArea' => triangleArea(),
        'polygon' => polygon(),
        'dataTable' => dataTable(),
        'cmpAverages' => cmpAverages(),
        _ => throw ArgumentError(kind),
      };

  // ---------------------------------------------------------------- arithmetic

  Question percentOf() {
    int p, base;
    do {
      p = pick([5, 10, 12, 15, 20, 25, 30, 35, 40, 45, 60, 75]);
      base = i(2, 40) * 20;
    } while (p * base % 100 != 0);
    final ans = p * base ~/ 100;
    return mcq(
      'percentOf',
      l('كم يساوي $p% من $base؟', 'What is $p% of $base?'),
      '$ans',
      [n((p + 5) * base / 100), n((p - 5) * base / 100), n(p * base / 10), '${ans * 2}', n(base / p)],
      l('$p% من $base = ($p ÷ 100) × $base = $ans', '$p% of $base = ($p ÷ 100) × $base = $ans'),
    );
  }

  Question percentChange() {
    int old, pct;
    do {
      old = pick([40, 50, 60, 80, 120, 150, 160, 200, 240, 250, 400, 500]);
      pct = pick([10, 20, 25, 30, 40, 50, 60, 75]);
    } while (old * pct % 100 != 0);
    final up = r.nextBool();
    final nw = up ? old + old * pct ~/ 100 : old - old * pct ~/ 100;
    final diff = (nw - old).abs();
    return mcq(
      'percentChange',
      up
          ? l('ارتفع سعر سلعة من $old ريال إلى $nw ريال. ما نسبة الزيادة؟', 'A price rose from $old to $nw. What is the percentage increase?')
          : l('انخفض سعر سلعة من $old ريال إلى $nw ريال. ما نسبة الانخفاض؟', 'A price fell from $old to $nw. What is the percentage decrease?'),
      '$pct%',
      ['${(diff / nw * 100).round()}%', '${pct + 5}%', '${pct - 5}%', '$diff%', '${pct * 2}%'],
      l('نسبة التغير = الفرق ÷ القيمة الأصلية × 100 = $diff ÷ $old × 100 = $pct%',
          'Change = difference ÷ original × 100 = $diff ÷ $old × 100 = $pct%'),
    );
  }

  Question discount() {
    int price, d;
    do {
      price = i(4, 100) * 20;
      d = pick([10, 15, 20, 25, 30, 40, 50]);
    } while (price * d % 100 != 0);
    final off = price * d ~/ 100;
    final fin = price - off;
    return mcq(
      'discount',
      l('سعر جهاز $price ريال، وعليه خصم $d%. كم سعره بعد الخصم؟', 'A device costs $price with a $d% discount. What is the price after the discount?'),
      '$fin',
      ['$off', '${price - d}', '${fin + price ~/ 20}', '${fin - price ~/ 20}', '${price + off}'],
      l('قيمة الخصم = $d% × $price = $off، والسعر بعد الخصم = $price − $off = $fin',
          'Discount = $d% × $price = $off, so the price = $price − $off = $fin'),
    );
  }

  Question fractions() {
    final b = i(2, 9), d = i(2, 9);
    final a = i(1, b - 1 < 1 ? 1 : b - 1), c = i(1, d - 1 < 1 ? 1 : d - 1);
    final sub = r.nextInt(3) == 0 && Frac(a, b) > Frac(c, d);
    final res = sub ? Frac(a, b) - Frac(c, d) : Frac(a, b) + Frac(c, d);
    final wrong = sub ? Frac(a - c, (b - d).abs() == 0 ? b : (b - d).abs()) : Frac(a + c, b + d);
    final lcd = Frac.lcm(b, d);
    return mcq(
      'fractions',
      l('ما ناتج: $a/$b ${sub ? '−' : '+'} $c/$d ؟', 'Evaluate: $a/$b ${sub ? '−' : '+'} $c/$d'),
      fr(res),
      [fr(wrong), fr(Frac(a * c, b * d)), fr(res + Frac(1, lcd)), fr(res - Frac(1, lcd)), fr(res * Frac(2, 1))],
      l('نوحّد المقامات على $lcd: ${a * lcd ~/ b}/$lcd ${sub ? '−' : '+'} ${c * lcd ~/ d}/$lcd = ${fr(res)}',
          'Common denominator $lcd: ${a * lcd ~/ b}/$lcd ${sub ? '−' : '+'} ${c * lcd ~/ d}/$lcd = ${fr(res)}'),
    );
  }

  Question orderOps() {
    final a = i(2, 30), b = i(2, 9), c = i(2, 9), d = i(1, 20);
    final ans = a + b * c - d;
    return mcq(
      'orderOps',
      l('ما قيمة: $a + $b × $c − $d ؟', 'Evaluate: $a + $b × $c − $d'),
      '$ans',
      ['${(a + b) * c - d}', '${a + b * (c - d)}', '${a + b + c - d}', '${ans + b}', '${ans - c}'],
      l('الضرب قبل الجمع والطرح: $b × $c = ${b * c}، ثم $a + ${b * c} − $d = $ans',
          'Multiply first: $b × $c = ${b * c}, then $a + ${b * c} − $d = $ans'),
    );
  }

  Question missingAvg() {
    final m = i(20, 90);
    final known = [for (var k = 0; k < 4; k++) m + i(-15, 15)];
    final sum = known.reduce((a, b) => a + b);
    final ans = 5 * m - sum;
    if (ans <= 0) return missingAvg();
    return mcq(
      'missingAvg',
      l('متوسط خمسة أعداد $m، وأربعة منها: ${known.join('، ')}. ما العدد الخامس؟',
          'The mean of five numbers is $m; four of them are ${known.join(', ')}. What is the fifth?'),
      '$ans',
      ['$m', '${ans + 5}', '${ans - 5}', '${(sum / 4).round()}', '${ans + 10}'],
      l('مجموع الخمسة = 5 × $m = ${5 * m}، ومجموع الأربعة = $sum، فالخامس = ${5 * m} − $sum = $ans',
          'Total = 5 × $m = ${5 * m}; the four sum to $sum, so the fifth = ${5 * m} − $sum = $ans'),
    );
  }

  Question ratio() {
    int a, b;
    do {
      a = i(1, 7);
      b = i(1, 7);
    } while (a == b || Frac.gcd(a, b) != 1);
    final k = i(5, 60) * (r.nextBool() ? 10 : 5);
    final total = k * (a + b);
    return mcq(
      'ratio',
      l('قُسِّم مبلغ $total ريال بين أحمد وخالد بنسبة $a : $b. كم نصيب خالد؟',
          '$total is split between Ahmad and Khalid in the ratio $a : $b. How much does Khalid get?'),
      '${k * b}',
      ['${k * a}', n(total / 2), '${k * (b + 1)}', '${k * (b - 1)}', '${total ~/ b}'],
      l('مجموع الأجزاء = ${a + b}، والجزء الواحد = $total ÷ ${a + b} = $k، فنصيب خالد = $b × $k = ${k * b}',
          'Parts = ${a + b}; one part = $total ÷ ${a + b} = $k; Khalid gets $b × $k = ${k * b}'),
    );
  }

  Question work() {
    final (p, q, t) = pick([(3, 6, 2), (4, 12, 3), (6, 12, 4), (10, 15, 6), (12, 24, 8), (20, 30, 12), (6, 3, 2), (15, 10, 6), (12, 6, 4), (8, 24, 6), (5, 20, 4), (9, 18, 6)]);
    return mcq(
      'work',
      l('يُنجز عامل عملاً في $p أيام، ويُنجزه عامل آخر في $q يوماً. في كم يوماً يُنجزانه معاً؟',
          'One worker finishes a job in $p days and another in $q days. How many days do they take together?'),
      '$t',
      [n((p + q) / 2), '${p + q}', '${(p - q).abs()}', '${t + 1}', '${t + 2}'],
      l('في اليوم: 1/$p + 1/$q = 1/$t من العمل، إذن يُنجزانه في $t أيام',
          'Per day: 1/$p + 1/$q = 1/$t of the job, so together they take $t days'),
    );
  }

  Question speed() {
    final v = i(4, 12) * 10;
    final t = pick([1.5, 2, 2.5, 3, 4]);
    final d = v * t;
    return mcq(
      'speed',
      l('قطعت سيارة ${n(d)} كم في ${n(t)} ساعة. ما سرعتها بالكيلومتر في الساعة؟', 'A car covers ${n(d)} km in ${n(t)} hours. What is its speed in km/h?'),
      '$v',
      ['${v + 10}', '${v - 10}', n(d / (t + 1)), n(d * t), '${v + 5}'],
      l('السرعة = المسافة ÷ الزمن = ${n(d)} ÷ ${n(t)} = $v كم/ساعة', 'Speed = distance ÷ time = ${n(d)} ÷ ${n(t)} = $v km/h'),
    );
  }

  static const _sup = {'0': '⁰', '1': '¹', '2': '²', '3': '³', '4': '⁴', '5': '⁵', '6': '⁶', '7': '⁷', '8': '⁸', '9': '⁹', '-': '⁻'};
  static String pw(int base, int e) => '$base${'$e'.split('').map((c) => _sup[c]).join()}';

  Question powers() {
    final base = pick([2, 3]);
    final maxE = base == 2 ? 8 : 5;
    int a, b, c, e;
    do {
      a = i(2, 9);
      b = i(2, 9);
      c = i(2, 12);
      e = a + b - c;
    } while (e < 1 || e > maxE);
    int val(int k) => pow(base, k).toInt();
    return mcq(
      'powers',
      l('ما قيمة: ${pw(base, a)} × ${pw(base, b)} ÷ ${pw(base, c)} ؟', 'Evaluate: ${pw(base, a)} × ${pw(base, b)} ÷ ${pw(base, c)}'),
      '${val(e)}',
      ['${val(e + 1)}', if (e > 1) '${val(e - 1)}', '${base * e}', '${e * e}', '${val(e) + base}'],
      l('عند ضرب الأسس المتشابهة نجمع الأسس وعند القسمة نطرح: $a + $b − $c = $e، و${pw(base, e)} = ${val(e)}',
          'Add exponents when multiplying and subtract when dividing: $a + $b − $c = $e, and ${pw(base, e)} = ${val(e)}'),
    );
  }

  Question roots() {
    final a = i(3, 15), b = i(3, 15);
    final sum = a + b;
    final inner = a * a + b * b;
    final wrongRoot = sqrt(inner);
    return mcq(
      'roots',
      l('ما قيمة: √${a * a} + √${b * b} ؟', 'Evaluate: √${a * a} + √${b * b}'),
      '$sum',
      [if (wrongRoot == wrongRoot.roundToDouble()) n(wrongRoot) else '√$inner', '${sum + 1}', '${sum - 1}', '${a * b}', '${sum + 2}'],
      l('√${a * a} = $a و √${b * b} = $b، فالناتج $a + $b = $sum (لا يجوز جمع ما تحت الجذرين)',
          '√${a * a} = $a and √${b * b} = $b, so the sum is $sum (you cannot add under the roots)'),
    );
  }

  // ------------------------------------------------------------------- algebra

  Question linear() {
    final a = i(2, 9);
    var v = i(-10, 15);
    if (v == 0) v = 4;
    var b = i(-20, 20);
    if (b == 0) b = 5;
    final c = a * v + b;
    return mcq(
      'linear',
      l('إذا كان $a$x ${signed(b)} = $c فما قيمة $x؟', 'If $a$x ${signed(b)} = $c, what is $x?'),
      '$v',
      ['${v + 1}', '${v - 1}', '${-v}', if ((c + b) % a == 0) '${(c + b) ~/ a}', '${v + 2}'],
      l('$a$x = $c ${signed(-b)} = ${c - b}، إذن $x = ${c - b} ÷ $a = $v', '$a$x = $c ${signed(-b)} = ${c - b}, so $x = ${c - b} ÷ $a = $v'),
    );
  }

  Question system() {
    final a = i(3, 20);
    final b = i(1, a - 1);
    final s = a + b, d = a - b;
    return mcq(
      'system',
      l('إذا كان $x + $y = $s و $x − $y = $d، فما قيمة $x × $y؟', 'If $x + $y = $s and $x − $y = $d, what is $x × $y?'),
      '${a * b}',
      ['${s * d}', '${a * b + a}', '${(a + 1) * b}', '${a * (b + 1)}', '${a + b}'],
      l('بالجمع: 2$x = ${s + d} ⇒ $x = $a، ثم $y = $s − $a = $b، و $x × $y = ${a * b}',
          'Adding: 2$x = ${s + d} ⇒ $x = $a, then $y = $s − $a = $b, and $x × $y = ${a * b}'),
    );
  }

  Question evaluate() {
    final k = i(-5, 6), m = i(1, 7), c = i(-9, 9);
    final ans = k * k - m * k + c;
    return mcq(
      'evaluate',
      l('إذا كان $x = $k فما قيمة $x² − $m$x ${signed(c)} ؟', 'If $x = $k, what is $x² − $m$x ${signed(c)}?'),
      '$ans',
      ['${k * k + m * k + c}', '${-k * k - m * k + c}', '${2 * k - m * k + c}', '${ans + 1}', '${ans - 2}'],
      l('نعوّض: ($k)² − $m × ($k) ${signed(c)} = ${k * k} ${signed(-m * k)} ${signed(c)} = $ans',
          'Substitute: ($k)² − $m × ($k) ${signed(c)} = ${k * k} ${signed(-m * k)} ${signed(c)} = $ans'),
    );
  }

  Question arithSeq() {
    final a = i(-10, 30);
    var d = i(-9, 9);
    if (d == 0 || d == 1) d = 7;
    final terms = [for (var k = 0; k < 4; k++) a + k * d];
    final ans = a + 4 * d;
    return mcq(
      'arithSeq',
      l('ما العدد التالي في المتتابعة؟', 'What comes next in the sequence?'),
      '$ans',
      ['${ans + d}', '${ans - d}', '${ans + 1}', '${ans - 1}', '${terms.last * 2}'],
      l('الفرق بين كل حدين $d، إذن التالي = ${terms.last} ${signed(d)} = $ans', 'Each term changes by $d, so next = ${terms.last} ${signed(d)} = $ans'),
      figure: '${terms.join(sep)}$sep$qm',
    );
  }

  Question geoSeq() {
    final a = i(1, 5), q = pick([2, 3]);
    final terms = [for (var k = 0; k < 4; k++) a * pow(q, k).toInt()];
    final ans = terms.last * q;
    return mcq(
      'geoSeq',
      l('ما العدد التالي في المتتابعة؟', 'What comes next in the sequence?'),
      '$ans',
      ['${terms.last + (terms[3] - terms[2])}', '${ans + q}', '${ans - q}', '${terms.last * (q + 1)}', '${ans * 2}'],
      l('كل حد يساوي الحد السابق × $q، إذن التالي = ${terms.last} × $q = $ans', 'Each term is the previous × $q, so next = ${terms.last} × $q = $ans'),
      figure: '${terms.join(sep)}$sep$qm',
    );
  }

  Question percentEq() {
    int p, num;
    do {
      p = pick([5, 10, 15, 20, 25, 30, 40, 50, 60, 75]);
      num = i(2, 60) * 10;
    } while (p * num % 100 != 0);
    final part = p * num ~/ 100;
    return mcq(
      'percentEq',
      l('إذا كان $p% من عدد يساوي $part، فما هذا العدد؟', 'If $p% of a number is $part, what is the number?'),
      '$num',
      [n(part * p / 100), '${part * p}', '${num + part}', '${num - part}', '${num * 2}'],
      l('العدد = $part ÷ ($p ÷ 100) = $part × 100 ÷ $p = $num', 'Number = $part ÷ ($p ÷ 100) = $part × 100 ÷ $p = $num'),
    );
  }

  // ------------------------------------------------------------------ geometry

  Question rectangle() {
    final len = i(5, 20), w = i(2, len - 1);
    final p = 2 * (len + w);
    return mcq(
      'rectangle',
      l('مستطيل محيطه $p سم وطوله $len سم. ما مساحته؟', 'A rectangle has perimeter $p cm and length $len cm. What is its area?'),
      '${len * w}',
      ['${len * (p - len)}', '${(p ~/ 2) * (p ~/ 2) ~/ 4}', '${len * w + len}', '${len * (w + 1)}', '${2 * len * w}'],
      l('العرض = $p ÷ 2 − $len = $w، والمساحة = $len × $w = ${len * w} سم²', 'Width = $p ÷ 2 − $len = $w; area = $len × $w = ${len * w} cm²'),
    );
  }

  Question circle() {
    final rad = i(3, 12);
    final area = r.nextBool();
    String p(int k) => '$kπ';
    return area
        ? mcq(
            'circle',
            l('دائرة نصف قطرها $rad سم. ما مساحتها؟', 'A circle has radius $rad cm. What is its area?'),
            p(rad * rad),
            [p(2 * rad), p(rad), p(2 * rad * rad), p(4 * rad)],
            l('المساحة = π نق² = π × $rad² = ${rad * rad}π سم²', 'Area = πr² = π × $rad² = ${rad * rad}π cm²'),
          )
        : mcq(
            'circle',
            l('دائرة نصف قطرها $rad سم. ما محيطها؟', 'A circle has radius $rad cm. What is its circumference?'),
            p(2 * rad),
            [p(rad * rad), p(rad), p(4 * rad), p(2 * rad * rad)],
            l('المحيط = 2π نق = 2 × π × $rad = ${2 * rad}π سم', 'Circumference = 2πr = 2 × π × $rad = ${2 * rad}π cm'),
          );
  }

  Question triangle() {
    final a = i(3, 14) * 5, b = i(3, 14) * 5;
    if (a + b >= 170) return triangle();
    final c = 180 - a - b;
    return mcq(
      'triangle',
      l('في مثلث، قياس زاويتين $a° و $b°. ما قياس الزاوية الثالثة؟', 'Two angles of a triangle are $a° and $b°. What is the third?'),
      '$c°',
      ['${180 - a}°', '${360 - a - b}°', '${(c + 10)}°', '${(c - 10).abs()}°', '${90 - (a - b).abs() ~/ 2}°'],
      l('مجموع زوايا المثلث 180°، إذن 180 − $a − $b = $c°', 'Angles sum to 180°, so 180 − $a − $b = $c°'),
    );
  }

  Question isosceles() {
    final v = i(10, 70) * 2;
    final base = (180 - v) ~/ 2;
    return mcq(
      'isosceles',
      l('مثلث متطابق الضلعين، قياس زاوية رأسه $v°. ما قياس إحدى زاويتي القاعدة؟', 'An isosceles triangle has a vertex angle of $v°. What is each base angle?'),
      '$base°',
      ['${180 - v}°', '$v°', '${base + 10}°', '${(base - 10).abs()}°', '${v ~/ 2}°'],
      l('زاويتا القاعدة متساويتان: (180 − $v) ÷ 2 = $base°', 'Base angles are equal: (180 − $v) ÷ 2 = $base°'),
    );
  }

  Question pythagoras() {
    final (a0, b0, c0) = pick([(3, 4, 5), (5, 12, 13), (8, 15, 17), (7, 24, 25), (20, 21, 29)]);
    final k = c0 > 20 ? 1 : i(1, 4);
    final a = a0 * k, b = b0 * k, c = c0 * k;
    final findLeg = r.nextBool();
    return findLeg
        ? mcq(
            'pythagoras',
            l('مثلث قائم الزاوية طول وتره $c سم وأحد ضلعي القائمة $a سم. ما طول الضلع الآخر؟',
                'A right triangle has hypotenuse $c cm and one leg $a cm. How long is the other leg?'),
            '$b',
            ['${c - a}', '${c + a}', '${b + 1}', '${b - 1}', '${b + k}'],
            l('$c² − $a² = ${c * c} − ${a * a} = ${b * b}، والجذر = $b', '$c² − $a² = ${c * c} − ${a * a} = ${b * b}; root = $b'),
          )
        : mcq(
            'pythagoras',
            l('مثلث قائم الزاوية طولا ضلعي القائمة $a سم و $b سم. ما طول الوتر؟', 'A right triangle has legs $a cm and $b cm. How long is the hypotenuse?'),
            '$c',
            ['${a + b}', '${c + 1}', '${c - 1}', '${c + 2}', '${b + 1}'],
            l('الوتر² = $a² + $b² = ${a * a + b * b}، إذن الوتر = $c', 'Hypotenuse² = $a² + $b² = ${a * a + b * b}, so it is $c'),
          );
  }

  Question squareDiag() {
    final d = i(2, 10) * 2;
    return mcq(
      'squareDiag',
      l('مربع طول قطره $d سم. ما مساحته؟', 'A square has a diagonal of $d cm. What is its area?'),
      '${d * d ~/ 2}',
      ['${d * d}', '${d * d ~/ 4}', '${2 * d}', '${d * d ~/ 2 + d}'],
      l('مساحة المربع = (القطر²) ÷ 2 = $d² ÷ 2 = ${d * d ~/ 2} سم²', 'Area = diagonal² ÷ 2 = $d² ÷ 2 = ${d * d ~/ 2} cm²'),
    );
  }

  Question cube() {
    final e = i(2, 9);
    final vol = r.nextBool();
    return vol
        ? mcq(
            'cube',
            l('مكعب طول حرفه $e سم. ما حجمه؟', 'A cube has edge $e cm. What is its volume?'),
            '${e * e * e}',
            ['${6 * e * e}', '${e * e}', '${3 * e}', '${12 * e}'],
            l('الحجم = الحرف³ = $e³ = ${e * e * e} سم³', 'Volume = edge³ = $e³ = ${e * e * e} cm³'),
          )
        : mcq(
            'cube',
            l('مكعب طول حرفه $e سم. ما مساحته الكلية؟', 'A cube has edge $e cm. What is its total surface area?'),
            '${6 * e * e}',
            ['${e * e * e}', '${4 * e * e}', '${e * e}', '${12 * e}'],
            l('المساحة الكلية = 6 × الحرف² = 6 × ${e * e} = ${6 * e * e} سم²', 'Surface area = 6 × edge² = 6 × ${e * e} = ${6 * e * e} cm²'),
          );
  }

  // -------------------------------------------------------------------- stats

  List<int> _list(int len, int lo, int hi) => [for (var k = 0; k < len; k++) i(lo, hi)];

  Question median() {
    List<int> xs;
    List<int> sorted;
    do {
      xs = _list(7, 2, 40);
      sorted = [...xs]..sort();
    } while (xs[3] == sorted[3] || xs.toSet().length < 6);
    final med = sorted[3];
    final mean = xs.reduce((a, b) => a + b) / 7;
    return mcq(
      'median',
      l('ما الوسيط للأعداد التالية؟', 'What is the median of these numbers?'),
      '$med',
      ['${xs[3]}', n(double.parse(mean.toStringAsFixed(1))), '${sorted[2]}', '${sorted[4]}', '${sorted.last - sorted.first}'],
      l('نرتّبها: ${sorted.join('، ')}؛ والوسيط هو العدد الأوسط = $med', 'Sorted: ${sorted.join(', ')}; the middle value is $med'),
      figure: xs.join(sep),
    );
  }

  Question mode() {
    final m = i(2, 30);
    final others = <int>{};
    while (others.length < 4) {
      final v = i(2, 30);
      if (v != m) others.add(v);
    }
    final o = others.toList();
    final xs = [m, m, m, o[0], o[0], o[1], o[2], o[3]]..shuffle(r);
    return mcq(
      'mode',
      l('ما المنوال للأعداد التالية؟', 'What is the mode of these numbers?'),
      '$m',
      ['${o[0]}', '${o[1]}', '${o[2]}', '${o[3]}'],
      l('المنوال هو الأكثر تكراراً: $m تكرر 3 مرات', 'The mode is the most frequent value: $m appears 3 times'),
      figure: xs.join(sep),
    );
  }

  Question probability() {
    final red = i(1, 9), blue = i(1, 9), green = i(1, 9);
    final total = red + blue + green;
    final p = Frac(red, total);
    return mcq(
      'probability',
      l('كيس فيه $red كرات حمراء و$blue زرقاء و$green خضراء. سُحبت كرة عشوائياً، ما احتمال أن تكون حمراء؟',
          'A bag holds $red red, $blue blue and $green green balls. One is drawn at random. What is the probability it is red?'),
      fr(p),
      [fr(Frac(red, blue + green)), fr(Frac(blue + green, total)), fr(Frac(1, total)), fr(Frac(1, 3)), fr(Frac(red + 1, total))],
      l('الاحتمال = عدد الحمراء ÷ عدد الكرات = $red ÷ $total = ${fr(p)}', 'Probability = red ÷ total = $red ÷ $total = ${fr(p)}'),
    );
  }

  Question range() {
    final xs = _list(6, 1, 60);
    final mx = xs.reduce(max), mn = xs.reduce(min);
    if (mx == mn) return range();
    return mcq(
      'range',
      l('ما المدى للأعداد التالية؟', 'What is the range of these numbers?'),
      '${mx - mn}',
      ['$mx', '${mx + mn}', '${xs.last - xs.first}'.replaceAll('-', ''), '${mx - mn + 1}', '${mx - mn - 1}'],
      l('المدى = أكبر قيمة − أصغر قيمة = $mx − $mn = ${mx - mn}', 'Range = largest − smallest = $mx − $mn = ${mx - mn}'),
      figure: xs.join(sep),
    );
  }

  Question mean() {
    final m = i(10, 60);
    final xs = [for (var k = 0; k < 4; k++) m + i(-10, 10)];
    xs.add(5 * m - xs.reduce((a, b) => a + b));
    if (xs.last <= 0) return mean();
    xs.shuffle(r);
    final sorted = [...xs]..sort();
    return mcq(
      'mean',
      l('ما الوسط الحسابي للأعداد التالية؟', 'What is the mean of these numbers?'),
      '$m',
      ['${m + 1}', '${m - 1}', '${sorted[2]}' == '$m' ? '${m + 2}' : '${sorted[2]}', '${5 * m}', '${m + 3}'],
      l('المجموع = ${5 * m}، والوسط = ${5 * m} ÷ 5 = $m', 'Sum = ${5 * m}; mean = ${5 * m} ÷ 5 = $m'),
      figure: xs.join(sep),
    );
  }

  // --------------------------------------------------------------- comparisons

  Question cmpFraction() {
    final b = i(3, 12), a = i(1, b - 1);
    final f = Frac(a, b);
    // A decimal near the fraction, sometimes equal.
    final dec = r.nextInt(4) == 0 && (1000 * a) % b == 0 ? a / b : double.parse(((a / b) + pick([-0.05, -0.02, 0.01, 0.03, 0.05])).toStringAsFixed(2));
    final decF = Frac((dec * 1000).round(), 1000);
    final ans = orderF(f, decF);
    return cmp('cmpFraction', l('قارن بين القيمتين:', 'Compare the two quantities:'), '$a/$b', n(dec), ans,
        l('$a/$b ≈ ${(a / b).toStringAsFixed(3)}، بينما القيمة الثانية ${n(dec)}', '$a/$b ≈ ${(a / b).toStringAsFixed(3)}, while B is ${n(dec)}'));
  }

  Question cmpPercent() {
    final p = i(2, 9) * 5, q = i(2, 18) * 10;
    final swap = r.nextInt(3) == 0;
    final a = '$p% ${l('من', 'of')} $q';
    final int bP = swap ? q : p + pick(const [-5, 5]);
    final bQ = swap ? p : q;
    final b = '$bP% ${l('من', 'of')} $bQ';
    final va = Frac(p * q, 100), vb = Frac(bP * bQ, 100);
    return cmp('cmpPercent', l('قارن بين القيمتين:', 'Compare the two quantities:'), a, b, orderF(va, vb),
        l('$a = ${fr(va)}، و $b = ${fr(vb)}${swap ? ' (س% من ص = ص% من س دائماً)' : ''}',
            '$a = ${fr(va)}, and $b = ${fr(vb)}${swap ? ' (x% of y always equals y% of x)' : ''}'));
  }

  Question cmpPowers() {
    final (a, b, c, d) = pick([(2, 10, 10, 3), (3, 4, 4, 3), (2, 6, 4, 3), (5, 2, 2, 5), (2, 5, 5, 2), (3, 3, 2, 5), (4, 3, 8, 2), (2, 8, 4, 4), (9, 2, 3, 4), (6, 2, 2, 6)]);
    final va = pow(a, b), vb = pow(c, d);
    return cmp('cmpPowers', l('قارن بين القيمتين:', 'Compare the two quantities:'), pw(a, b), pw(c, d), order(va, vb),
        l('${pw(a, b)} = $va، و ${pw(c, d)} = $vb', '${pw(a, b)} = $va, and ${pw(c, d)} = $vb'));
  }

  Question cmpVariable() {
    final cases = [
      ('$x > 1', '$x²', x, 0, l('لأي عدد أكبر من 1 يكون مربعه أكبر منه', 'For any number above 1 its square is larger')),
      ('0 < $x < 1', '$x²', x, 1, l('مربع الكسر بين 0 و1 أصغر منه، مثل (½)² = ¼', 'Squaring a fraction between 0 and 1 makes it smaller, e.g. (½)² = ¼')),
      (l('$x عدد حقيقي', '$x is a real number'), '$x²', x, 3,
          l('عند $x = 2 الأولى أكبر، وعند $x = ½ الثانية أكبر، وعند $x = 1 متساويتان', 'At $x = 2 A is greater, at $x = ½ B is greater, at $x = 1 they are equal')),
      ('$x < 0', '$x³', '$x²', 1, l('مكعب العدد السالب سالب، ومربعه موجب', 'A negative number cubed is negative; squared it is positive')),
      (l('$x عدد صحيح موجب', '$x is a positive integer'), '2$x', '$x + 1', 3,
          l('عند $x = 1 متساويتان، وعند $x = 2 الأولى أكبر', 'At $x = 1 they are equal; at $x = 2 A is greater')),
      ('$x ≠ 0', '$x²', '−$x²', 0, l('$x² موجب دائماً و −$x² سالب دائماً', '$x² is always positive and −$x² always negative')),
      ('$x > 0', '1/$x', x, 3, l('عند $x = ½ الأولى أكبر، وعند $x = 2 الثانية أكبر', 'At $x = ½ A is greater; at $x = 2 B is greater')),
      ('$x + $y = 10 , $x − $y = 2', x, y, 0, l('بالحل: $x = 6 و $y = 4', 'Solving: $x = 6 and $y = 4')),
      ('3$x = 2$y , $x > 0', x, y, 1, l('$y = 1.5$x و $x موجب، إذن $y أكبر', '$y = 1.5$x and $x is positive, so $y is larger')),
    ];
    final (given, a, b, ans, why) = pick(cases);
    return cmp('cmpVariable', l('إذا كان $given فقارن بين القيمتين:', 'Given $given, compare:'), a, b, ans, why);
  }

  Question cmpRoots() {
    final (a, b, c) = pick([(9, 16, 25), (36, 64, 100), (16, 9, 49), (25, 144, 169), (4, 9, 13), (49, 1, 64)]);
    // √a + √b against √c (or √(a+b)).
    final sa = sqrt(a).round(), sb = sqrt(b).round();
    final useSum = r.nextBool();
    final right = useSum ? '√${a + b}' : '√$c';
    final rv = useSum ? sqrt(a + b) : sqrt(c);
    final lv = (sa + sb).toDouble();
    return cmp('cmpRoots', l('قارن بين القيمتين:', 'Compare the two quantities:'), '√$a + √$b', right, order(double.parse(lv.toStringAsFixed(6)), double.parse(rv.toStringAsFixed(6))),
        l('√$a + √$b = $sa + $sb = ${sa + sb}، و $right ≈ ${rv.toStringAsFixed(2)}', '√$a + √$b = $sa + $sb = ${sa + sb}, and $right ≈ ${rv.toStringAsFixed(2)}'));
  }

  // ------------------------------------------------------------ more types

  Question profit() {
    int cost, p;
    do {
      cost = i(4, 60) * 20;
      p = pick([10, 15, 20, 25, 30, 40, 50]);
    } while (cost * p % 100 != 0);
    final gain = cost * p ~/ 100;
    final loss = r.nextInt(3) == 0;
    final sell = loss ? cost - gain : cost + gain;
    return mcq(
      'profit',
      loss
          ? l('اشترى تاجر بضاعة بـ $cost ريال وباعها بخسارة $p%. بكم باعها؟', 'A trader bought goods for $cost and sold them at a $p% loss. What was the selling price?')
          : l('اشترى تاجر بضاعة بـ $cost ريال وباعها بربح $p%. بكم باعها؟', 'A trader bought goods for $cost and sold them at a $p% profit. What was the selling price?'),
      '$sell',
      ['$gain', '${loss ? cost + gain : cost - gain}', '${loss ? cost - p : cost + p}', '${sell + cost ~/ 20}', '${sell - cost ~/ 20}'],
      l('${loss ? 'الخسارة' : 'الربح'} = $p% × $cost = $gain، فسعر البيع = $cost ${loss ? '−' : '+'} $gain = $sell',
          '${loss ? 'Loss' : 'Profit'} = $p% × $cost = $gain, so the price = $cost ${loss ? '−' : '+'} $gain = $sell'),
    );
  }

  Question clock() {
    final h = i(1, 12);
    final m = pick([0, 10, 20, 30, 40, 50]);
    final raw = (30 * (h % 12) - 5.5 * m).abs();
    final a = (raw > 180 ? 360 - raw : raw).round();
    final mm = m.toString().padLeft(2, '0');
    final naive = (30 * (h % 12) - 6 * m).abs() % 360;
    return mcq(
      'clock',
      l('ما قياس الزاوية الصغرى بين عقربي الساعة عند $h:$mm؟', 'What is the smaller angle between the clock hands at $h:$mm?'),
      '$a°',
      ['${naive > 180 ? 360 - naive : naive}°', '${360 - a}°', '${(a + 30) % 360}°', '${(a - 15).abs()}°', '${(a + 15) % 360}°'],
      l('عقرب الساعات = 30 × $h + 0.5 × $m = ${n(30 * (h % 12) + 0.5 * m)}°، وعقرب الدقائق = 6 × $m = ${6 * m}°، والفرق = $a°',
          'Hour hand = 30 × $h + 0.5 × $m = ${n(30 * (h % 12) + 0.5 * m)}°, minute hand = 6 × $m = ${6 * m}°, difference = $a°'),
    );
  }

  Question remainder() {
    final d = i(3, 12), q = i(5, 40);
    final rem = i(1, d - 1);
    final num = d * q + rem;
    return mcq(
      'remainder',
      l('ما باقي قسمة $num على $d؟', 'What is the remainder when $num is divided by $d?'),
      '$rem',
      ['$q', '${d - rem == rem ? rem + 1 : d - rem}', '0', '${rem + 1 == d ? rem - 1 : rem + 1}', '$d'],
      l('$num = $d × $q + $rem، إذن الباقي $rem', '$num = $d × $q + $rem, so the remainder is $rem'),
    );
  }

  Question ages() {
    final son = i(4, 18), k = pick([2, 3, 4]), yrs = i(2, 10);
    final total = (k + 1) * son + 2 * yrs;
    return mcq(
      'ages',
      l('عمر أب الآن $k أضعاف عمر ابنه، وبعد $yrs سنوات يصبح مجموع عمريهما $total سنة. كم عمر الابن الآن؟',
          'A father is $k times as old as his son. In $yrs years their ages will add up to $total. How old is the son now?'),
      '$son',
      ['${k * son}', '${son + yrs}', '${son - 1}', '${son + 1}', '${total ~/ (k + 1)}'],
      l('نفرض عمر الابن $x: $x + $k$x + 2 × $yrs = $total ⇒ ${k + 1}$x = ${total - 2 * yrs} ⇒ $x = $son',
          'Let the son be $x: $x + $k$x + 2 × $yrs = $total ⇒ ${k + 1}$x = ${total - 2 * yrs} ⇒ $x = $son'),
    );
  }

  Question consecutive() {
    final a = i(3, 60);
    final count = pick([3, 5]);
    final sum = count * a + count * (count - 1) ~/ 2;
    final mid = a + (count - 1) ~/ 2;
    final big = a + count - 1;
    return mcq(
      'consecutive',
      l('مجموع $count أعداد صحيحة متتالية يساوي $sum. ما أكبرها؟', 'The sum of $count consecutive integers is $sum. What is the largest?'),
      '$big',
      ['$a', '$mid', '${big + 1}', '${big - 1 == mid ? big + 2 : big - 1}', '${sum ~/ count + count}'],
      l('العدد الأوسط = $sum ÷ $count = $mid، فأكبرها = $mid + ${(count - 1) ~/ 2} = $big',
          'The middle number = $sum ÷ $count = $mid, so the largest = $mid + ${(count - 1) ~/ 2} = $big'),
    );
  }

  Question triangleArea() {
    int b, h;
    do {
      b = i(3, 24);
      h = i(3, 20);
    } while (b * h % 2 != 0);
    final area = b * h ~/ 2;
    return mcq(
      'triangleArea',
      l('مثلث طول قاعدته $b سم وارتفاعه $h سم. ما مساحته؟', 'A triangle has base $b cm and height $h cm. What is its area?'),
      '$area',
      ['${b * h}', '${b + h}', '${area + b}', '${area - h}', '${b * h * 2}'],
      l('المساحة = ½ × القاعدة × الارتفاع = ½ × $b × $h = $area سم²', 'Area = ½ × base × height = ½ × $b × $h = $area cm²'),
    );
  }

  Question polygon() {
    final sides = i(4, 12);
    final names = {
      'ar': {4: 'رباعي', 5: 'خماسي', 6: 'سداسي', 7: 'سباعي', 8: 'ثماني', 9: 'تساعي', 10: 'عشاري', 11: 'ذو 11 ضلعاً', 12: 'ذو 12 ضلعاً'},
      'en': {4: 'quadrilateral', 5: 'pentagon', 6: 'hexagon', 7: 'heptagon', 8: 'octagon', 9: 'nonagon', 10: 'decagon', 11: '11-sided polygon', 12: '12-sided polygon'},
    };
    final regular = r.nextBool() && 360 % sides == 0;
    if (regular) {
      final each = 180 - 360 ~/ sides;
      return mcq(
        'polygon',
        l('ما قياس الزاوية الداخلية لمضلع ${names['ar']![sides]} منتظم؟', 'What is each interior angle of a regular ${names['en']![sides]}?'),
        '$each°',
        ['${360 ~/ sides}°', '${(sides - 2) * 180}°', '${each + 10}°', '${each - 10}°', '${180 ~/ sides}°'],
        l('مجموع الزوايا = ($sides − 2) × 180 = ${(sides - 2) * 180}°، والزاوية الواحدة = ${(sides - 2) * 180} ÷ $sides = $each°',
            'Sum = ($sides − 2) × 180 = ${(sides - 2) * 180}°; each = ${(sides - 2) * 180} ÷ $sides = $each°'),
      );
    }
    final sum = (sides - 2) * 180;
    return mcq(
      'polygon',
      l('ما مجموع قياسات الزوايا الداخلية لمضلع ${names['ar']![sides]}؟', 'What is the sum of the interior angles of a ${names['en']![sides]}?'),
      '$sum°',
      ['${sides * 180}°', '${(sides - 1) * 180}°', '${(sides - 2) * 90}°', '360°', '${(sides - 3) * 180}°'],
      l('مجموع الزوايا الداخلية = (عدد الأضلاع − 2) × 180 = ($sides − 2) × 180 = $sum°', 'Sum of interior angles = (sides − 2) × 180 = ($sides − 2) × 180 = $sum°'),
    );
  }

  Question dataTable() {
    final months = en ? ['January', 'February', 'March', 'April'] : ['يناير', 'فبراير', 'مارس', 'أبريل'];
    final total = pick([100, 200, 400, 500]);
    final unit = total ~/ 20;
    // Four values, multiples of [unit], that add up to [total] and differ.
    List<int> vals;
    do {
      final a = i(1, 8), b = i(1, 8), c = i(1, 8);
      final d = 20 - a - b - c;
      vals = [a, b, c, d].map((x) => x * unit).toList();
    } while (vals.any((v) => v <= 0) || vals.toSet().length < 4);
    final table = [for (var k = 0; k < 4; k++) '${months[k]}: ${vals[k]}'].join('\n');
    final which = i(0, 3);
    final asPercent = r.nextBool();
    if (asPercent) {
      final pc = vals[which] * 100 ~/ total;
      return mcq(
        'dataTable',
        l('يوضح الجدول مبيعات متجر (بالوحدات) خلال أربعة أشهر. ما نسبة مبيعات ${months[which]} من المجموع؟',
            'The table shows a shop\'s sales (units) over four months. What share of the total was sold in ${months[which]}?'),
        '$pc%',
        ['${vals[which]}%', '${pc + 5}%', '${(pc - 5).abs()}%', '${100 - pc}%', '${pc * 2}%'],
        l('المجموع = $total، والنسبة = ${vals[which]} ÷ $total × 100 = $pc%', 'Total = $total; share = ${vals[which]} ÷ $total × 100 = $pc%'),
        figure: table,
      );
    }
    final mx = vals.reduce(max), mn = vals.reduce(min);
    return mcq(
      'dataTable',
      l('يوضح الجدول مبيعات متجر (بالوحدات) خلال أربعة أشهر. ما الفرق بين أعلى شهر وأقل شهر؟',
          'The table shows a shop\'s sales (units) over four months. What is the difference between the best and worst month?'),
      '${mx - mn}',
      ['$mx', '${mx + mn}', '${(total ~/ 4) - mn}', '${mx - mn + unit}', '${mx - mn - unit}'],
      l('أعلى قيمة $mx وأقل قيمة $mn، والفرق = ${mx - mn}', 'Highest $mx, lowest $mn; difference = ${mx - mn}'),
      figure: table,
    );
  }

  Question cmpAverages() {
    List<int> set3() {
      final m = i(4, 20), d = i(1, 6);
      return [m - d, m, m + d + i(0, 6)]..shuffle(r);
    }

    final a = set3(), b = set3();
    final meanA = Frac(a.reduce((x, y) => x + y), 3);
    final sb = [...b]..sort();
    final medB = Frac(sb[1]);
    return cmp(
      'cmpAverages',
      l('قارن بين القيمتين:', 'Compare the two quantities:'),
      l('متوسط ${a.join('، ')}', 'mean of ${a.join(', ')}'),
      l('وسيط ${b.join('، ')}', 'median of ${b.join(', ')}'),
      orderF(meanA, medB),
      l('المتوسط = ${a.reduce((x, y) => x + y)} ÷ 3 = ${fr(meanA)}، والوسيط بعد الترتيب (${sb.join('، ')}) = ${sb[1]}',
          'Mean = ${a.reduce((x, y) => x + y)} ÷ 3 = ${fr(meanA)}; median after sorting (${sb.join(', ')}) = ${sb[1]}'),
    );
  }
}

/// A session: [count] questions from [kindsList] (any Qudrat section when null).
List<Question> buildSession(Random r, String lang, int count, {List<String>? kindsList}) {
  final pool = kindsList ?? qudratKinds;
  final g = Gen(r, lang);
  final out = <Question>[];
  final seen = <String>{};
  var guard = 0;
  while (out.length < count && guard++ < count * 20) {
    // Spread the kinds evenly before repeating any.
    final kind = pool[(out.length + r.nextInt(pool.length)) % pool.length];
    final q = g.make(kind);
    if (seen.add(q.text + (q.figure ?? ''))) out.add(q);
  }
  return out;
}
