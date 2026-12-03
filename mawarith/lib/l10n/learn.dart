/// Short reference on the rules the calculator applies.
const Map<String, List<(String, String)>> learn = {
  'ar': [
    (
      'ترتيب الحقوق في التركة',
      'تُخرج أولاً تكاليف تجهيز الميت ودفنه، ثم تُسدَّد ديونه، ثم تُنفَّذ وصيته في حدود ثلث الباقي ولغير وارث، وما بقي يُقسم على الورثة.'
    ),
    (
      'الفروض المقدّرة',
      'النصف: الزوج إن لم يكن للميتة فرع وارث، والبنت الواحدة، وبنت الابن الواحدة، والأخت الشقيقة الواحدة، والأخت لأب الواحدة.\n'
          'الربع: الزوج مع الفرع الوارث، والزوجة أو الزوجات بدونه.\n'
          'الثمن: الزوجة أو الزوجات مع الفرع الوارث.\n'
          'الثلثان: البنتان فأكثر، وبنتا الابن فأكثر، والأختان الشقيقتان فأكثر، والأختان لأب فأكثر.\n'
          'الثلث: الأم بلا فرع وارث ولا جمع من الإخوة، والإخوة لأم اثنان فأكثر.\n'
          'السدس: الأب والجد مع الفرع الوارث، والأم مع الفرع الوارث أو جمع من الإخوة، والجدة، وبنت الابن مع البنت، والأخت لأب مع الشقيقة، والواحد من الإخوة لأم.'
    ),
    (
      'التعصيب',
      'العاصب يأخذ ما بقي بعد أصحاب الفروض، ويأخذ التركة كلها إن انفرد. ترتيبهم: الابن ثم ابن الابن، ثم الأب، ثم الجد، ثم الأخ الشقيق ثم الأخ لأب، ثم أبناؤهم، ثم الأعمام ثم أبناؤهم. والبنت مع الابن، والأخت مع أخيها، يرثون للذكر مثل حظ الأنثيين. والأخوات مع البنات عصبة يأخذن الباقي.'
    ),
    (
      'الحجب',
      'حجب الحرمان: أن يمنع وارثٌ أقرب وارثاً أبعد، كالابن يحجب الإخوة، والأب يحجب الجد والإخوة، والأم تحجب الجدات. لا يُحجب حجب حرمان: الزوجان والأبوان والابن والبنت.\n'
          'حجب النقصان: أن ينقص نصيب الوارث بوجود غيره، كالزوج من النصف إلى الربع بوجود الفرع الوارث.'
    ),
    (
      'العول والرد',
      'العول: إذا زادت الفروض على التركة نقصت أنصبة الجميع بنسبة فروضهم، مثل زوج وأختين شقيقتين: أصلها 6 وتعول إلى 7.\n'
          'الرد: إذا بقي شيء ولا عاصب، رُدّ على أصحاب الفروض غير الزوجين بنسبة فروضهم.'
    ),
    (
      'بين السعودية ومصر',
      'الجد مع الإخوة: في السعودية يحجبهم (المادة 212)، وفي مصر يقاسمهم كأخ بحد أدنى السدس (المادة 22).\n'
          'المشتركة: في مصر يشارك الأشقاءُ الإخوةَ لأم في الثلث (المادة 10)، وفي السعودية لا يرث الشقيق إن لم يبقَ شيء.\n'
          'أم الأب مع الأب: ترث في السعودية (المادة 214)، ويحجبها الأب في مصر.\n'
          'الوصية الواجبة للأحفاد الذين مات والدهم قبل المتوفى: معمول بها في مصر فقط.'
    ),
    (
      'موانع الإرث',
      'لا يرث القاتل عمداً من مورّثه، ولا توارث بين مسلم وغير مسلم. ويُشترط تحقق حياة الوارث وقت وفاة المورّث.'
    ),
  ],
  'en': [
    (
      'Order of claims on the estate',
      'First the funeral costs, then the debts, then any bequest up to one third of what is left (and not to an heir). The rest is divided among the heirs.'
    ),
    (
      'Fixed shares',
      'Half: the husband with no descendant; one daughter; one son\'s daughter; one full sister; one paternal sister.\n'
          'Quarter: the husband with a descendant; wife or wives with none.\n'
          'Eighth: wife or wives with a descendant.\n'
          'Two thirds: two or more daughters, son\'s daughters, full sisters or paternal sisters.\n'
          'Third: the mother with no descendant and fewer than two siblings; two or more maternal siblings.\n'
          'Sixth: father or grandfather with a descendant; the mother with a descendant or several siblings; the grandmother; a son\'s daughter with a daughter; a paternal sister with a full sister; one maternal sibling.'
    ),
    (
      'Residue (taʿsib)',
      'A residuary takes what is left after the fixed shares, or everything if alone. Order: son, son\'s son, father, grandfather, full brother, paternal brother, their sons, then uncles and their sons. A daughter with a son, or a sister with her brother, inherits half a male\'s share. Sisters with daughters take the residue.'
    ),
    (
      'Exclusion (hajb)',
      'A nearer heir can exclude a farther one: a son excludes siblings, the father excludes the grandfather and siblings, the mother excludes grandmothers. Spouses, parents, sons and daughters are never fully excluded.\n'
          'Some heirs only reduce others: the husband drops from a half to a quarter when there is a descendant.'
    ),
    (
      'ʿAwl and radd',
      'ʿAwl: when fixed shares exceed the estate, all are reduced in proportion — a husband and two full sisters: base 6 raised to 7.\n'
          'Radd: when something is left and there is no residuary, it returns to the fixed-share heirs other than a spouse, in proportion.'
    ),
    (
      'Saudi Arabia and Egypt',
      'Grandfather with siblings: excludes them in Saudi Arabia (art. 212); shares with them as a brother, at least a sixth, in Egypt (art. 22).\n'
          'Mushtaraka: in Egypt full siblings share the maternal siblings\' third (art. 10); in Saudi Arabia they get nothing if nothing is left.\n'
          'Father\'s mother with the father: inherits in Saudi Arabia (art. 214); excluded in Egypt.\n'
          'Obligatory bequest for grandchildren whose parent died first: Egypt only.'
    ),
    (
      'Bars to inheritance',
      'A deliberate killer does not inherit from the victim, and Muslims and non-Muslims do not inherit from each other. The heir must be alive at the time of death.'
    ),
  ],
};
