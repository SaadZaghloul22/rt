/// Who comes to the window, and how they talk.
class Person {
  final String id;
  final String name;

  /// Chances (0-1) of bargaining, of asking to pay later, and of paying a debt back.
  final double haggles;
  final double owes;
  final double honest;

  /// Seconds of waiting compared with the others.
  final double patience;
  final bool kid;
  final bool her;
  final bool tips;

  /// Buys many at once (for a building site).
  final bool bulk;
  final List<String> likes;
  final List<String> hello;

  /// `{x}` is the order.
  final List<String> asks;
  final List<String> bargain;
  final List<String> later;
  final List<String> happy;
  final List<String> angry;

  const Person(
    this.id,
    this.name, {
    this.haggles = 0,
    this.owes = 0,
    this.honest = 1,
    this.patience = 1,
    this.kid = false,
    this.her = false,
    this.tips = false,
    this.bulk = false,
    required this.likes,
    required this.hello,
    required this.asks,
    this.bargain = const [],
    this.later = const [],
    required this.happy,
    required this.angry,
  });

  String picture(String mood) => 'assets/art/${id}_$mood.png';
}

const people = <Person>[
  Person('hassan', 'أم حسن',
      her: true, haggles: .5, owes: .25, honest: .9, patience: 1.2,
      likes: ['tea', 'sugar', 'soap', 'biscuit', 'tissue'],
      hello: ['صباح الفل يا ابني.', 'يا رب يكون يومك خفيف.', 'أنا جايالك مخصوص أهو.'],
      asks: ['هات لأم حسن {x}.', 'عاوزة {x} والنبي.'],
      bargain: ['{t}؟ غالي عليا كده يا ابني! خليها {y} وأدعيلك.', 'ده أنا زبونة قديمة! {y} وخلاص.'],
      later: ['اكتبها على النوتة لحد ما أبو حسن يقبض.'],
      happy: ['ربنا يفتحها في وشك يا ابني!', 'تسلم إيدك، ربنا يباركلك.'],
      angry: ['بقى كده؟ ده أنا جارتك!', 'خلاص يا ابني، أروح لكشك تاني.']),
  Person('sayed', 'عم سيد',
      haggles: .15, owes: .4, honest: .85, patience: 1.3,
      likes: ['tea', 'sugar', 'seeds', 'battery', 'tissue'],
      hello: ['سلام عليكم يا كبير.', 'إيه أخبار السوق النهارده؟'],
      asks: ['شوفلي {x} يا ابني.', 'عندك {x}؟'],
      bargain: ['{t}؟ على أيامنا كانت بقرشين! خليها {y}.'],
      later: ['اكتبها يا ابني، المعاش ينزل وأسدد على طول.'],
      happy: ['راجل محترم وابن أصول.', 'عمار يا كشك!'],
      angry: ['لا إله إلا الله.. ماشي يا ابني.', 'الدنيا اتغيرت خالص.']),
  Person('hamada', 'حمادة',
      kid: true, patience: 1,
      likes: ['chips', 'lolly', 'gum', 'icecream', 'juice'],
      hello: ['عمو عمو عمو!', 'عمو، أنا جيت لوحدي!'],
      asks: ['عاوز {x}!', 'هات {x} بسرعة قبل ما ماما تنادي.'],
      happy: ['هيييه! شكرًا يا عمو!', 'إنت أحسن كشك في الدنيا!'],
      angry: ['هقول لبابا!', 'مش لاعب معاك تاني.']),
  Person('medhat', 'الأستاذ مدحت',
      patience: .75,
      likes: ['water', 'card', 'gum', 'tissue', 'notebook'],
      hello: ['مساء الخير.', 'بعد إذن حضرتك.'],
      asks: ['من فضلك {x}.', 'محتاج {x} لو تكرمت.'],
      happy: ['خدمة ممتازة، شكرًا جزيلًا.', 'منظم ومحترم. أحييك.'],
      angry: ['الوقت من دهب يا أستاذ.', 'هكتب شكوى في الموضوع ده.']),
  Person('basant', 'بسنت',
      her: true, haggles: .1, owes: .1, honest: .7,
      likes: ['card', 'choco', 'juice', 'chips', 'water'],
      hello: ['هاي! ثواني أوطّي الأغنية.', 'عندي امتحان ومش عارفة حاجة.'],
      asks: ['ممكن {x}؟', 'عاوزة {x} بليز.'],
      bargain: ['{t}؟ أنا طالبة والله، {y} ينفع؟'],
      later: ['نسيت المحفظة في الكلية! هجيبهملك بكرة.'],
      happy: ['إنت عسل! شكرًا.', 'أنقذت مذاكرتي والله.'],
      angry: ['أوكي.. مش لطيف خالص.', 'هنزل عنك بوست.']),
  Person('shawky', 'المعلم شوقي',
      tips: true, patience: 1.1,
      likes: ['tea', 'sugar', 'cola', 'seeds', 'soap'],
      hello: ['يا صباح الجمال على الحلوين!', 'نوّرت الحارة يا ريس!'],
      asks: ['شوف المعلم عاوز إيه: {x}.', 'هات {x} وسلامتك.'],
      happy: ['ابن حلال مصفّي! الله ينوّر.', 'أيوه كده الشغل!'],
      angry: ['أنا المعلم شوقي يا جدع!', 'لا، دي مش شغلانة.']),
  Person('toto', 'توتو',
      haggles: .25, owes: .6, honest: .25, patience: .9,
      likes: ['cola', 'chips', 'card', 'gum', 'choco'],
      hello: ['إيه يا زميلي.', 'صاحبي وحبيبي!'],
      asks: ['ناولني {x} كده.', 'عاوز {x} يا كبير.'],
      bargain: ['{t}؟ خليها {y} عشان العِشرة.'],
      later: ['اكتبها عليا، بكرة الصبح تكون في إيدك.', 'مش معايا دلوقتي، إنت عارفني يعني.'],
      happy: ['حبيبي يا برنس!', 'جدع والله.'],
      angry: ['ماشي يا عم، افتكرها.', 'بقى دي صحوبية؟']),
  Person('mona', 'دكتورة منى',
      her: true, patience: .7,
      likes: ['water', 'tissue', 'juice', 'card', 'soap'],
      hello: ['معلش مستعجلة، عندي نبطشية.', 'أهلًا، لسه خارجة من العيادة.'],
      asks: ['{x} لو سمحت.', 'محتاجة {x} بسرعة.'],
      happy: ['شكرًا، ربنا يديك الصحة.', 'سريع وشاطر!'],
      angry: ['العيانين مستنييني!', 'لا، مش هقدر أستنى أكتر من كده.']),
  Person('ramy', 'كابتن رامي',
      patience: .95,
      likes: ['water', 'juice', 'biscuit', 'battery'],
      hello: ['يا بطل! لسه مخلّص تمرين.', 'مية وعشرين ضغط النهارده!'],
      asks: ['إديني {x} يا وحش.', 'هات {x}، العضلة عطشانة.'],
      happy: ['قوة يا بطل!', 'كده تمام، عاش!'],
      angry: ['الكتلة العضلية بتضيع!', 'مش كده يا كابتن.']),
  Person('fathia', 'الحاجة فتحية',
      her: true, owes: .15, honest: 1, patience: 1.7, tips: true,
      likes: ['sugar', 'tea', 'soap', 'biscuit', 'water'],
      hello: ['إزيك يا ضنايا؟ كلت ولا لسه؟', 'على مهلك يا حبيبي، أنا مش مستعجلة.'],
      asks: ['هاتلي {x} يا ضنايا.', 'عاوزة {x}، ربنا يرضى عنك.'],
      later: ['نسيت الكيس في البيت يا ضنايا، هبعتهملك مع الواد.'],
      happy: ['يا رب أشوفك عريس!', 'ربنا يسترك دنيا وآخرة.'],
      angry: ['كده يا ضنايا؟ زعلتني.', 'خلاص، الله يسامحك.']),
  Person('fawzy', 'الأسطى فوزي',
      haggles: .15, patience: .55,
      likes: ['water', 'cola', 'gum', 'seeds', 'biscuit'],
      hello: ['بسرعة يا نجم، العربية راكنة صف تاني!', 'الركاب هيموّتوني!'],
      asks: ['هات {x} على الطاير!', '{x} يا نجم، وخفّ إيدك.'],
      bargain: ['{t}؟ البنزين غِلي عليا يا نجم. {y} ونمشي.'],
      happy: ['سريع زي الميكروباص!', 'حبيب السواقين كلهم!'],
      angry: ['الإشارة فتحت، سلام!', 'ضيّعت عليا دور!']),
  Person('salma', 'سلمى',
      her: true, kid: true, patience: 1.1,
      likes: ['lolly', 'icecream', 'biscuit', 'juice', 'choco'],
      hello: ['عمو، ممكن أقولك حاجة؟', 'ماما قالتلي حاجة واحدة بس.'],
      asks: ['ممكن {x}؟', 'أنا عاوزة {x}.'],
      happy: ['شكرًا يا عمو يا قمر!', 'هديك رسمة بكرة!'],
      angry: ['هعيّط.', 'إنت مش صاحبي.']),
  Person('karim', 'كريم العريس',
      patience: .85, tips: true,
      likes: ['gum', 'tissue', 'choco', 'cola', 'water'],
      hello: ['ادعيلي، رايح أتقدّم النهارده!', 'شكلي حلو؟ قول بصراحة.'],
      asks: ['إلحقني بـ{x}!', 'عاوز {x} قبل ما أتأخر على الناس.'],
      happy: ['ده وشك حلو عليا!', 'هعزمك على الفرح!'],
      angry: ['هتبوّظ الجوازة!', 'أنا متوتر لوحدي أصلًا!']),
  Person('waleed', 'البشمهندس وليد',
      bulk: true, haggles: .3, patience: 1.2,
      likes: ['water', 'biscuit', 'tea', 'cola', 'chips'],
      hello: ['عندي رجالة في الموقع لسه ما فطروش.', 'السقف اتصب الحمد لله!'],
      asks: ['عاوز {x} للرجالة.', 'جهّزلي {x}.'],
      bargain: ['دي طلبية كبيرة! {t}؟ خليها {y}.'],
      happy: ['الله ينوّر، الرجالة هتدعيلك.', 'من بكرة إنت المورّد بتاعنا.'],
      angry: ['الشغل واقف بسببك!', 'هشوف حد تاني يا هندسة.']),
  Person('abla', 'أبلة هدى',
      her: true, haggles: .1, owes: .1, honest: 1, patience: 1.1,
      likes: ['notebook', 'tea', 'water', 'biscuit', 'tissue'],
      hello: ['العيال طلّعوا عيني النهارده.', 'صباح النور. واقف عدل كده، برافو.'],
      asks: ['لو سمحت {x}.', 'إديني {x} يا شاطر.'],
      bargain: ['{t}؟ راجع الجمع تاني.. خليها {y}.'],
      later: ['هسيبها على النوتة لأول الشهر، ممكن؟'],
      happy: ['ممتاز! عشرة على عشرة.', 'نجمة ليك النهارده.'],
      angry: ['كده هتجيب ولي أمرك!', 'ضعيف جدًا في خدمة الزباين.']),
];

final personById = {for (final p in people) p.id: p};
