/// What the kiosk sells. Every selling price is a multiple of five so change stays easy.
class Good {
  final String id;
  final String name;
  final int buy;
  final int sell;

  /// The upgrade that puts it on the shelf; null means it is there from day one.
  final String? needs;
  final bool cold;
  const Good(this.id, this.name, this.buy, this.sell, {this.needs, this.cold = false});

  String get picture => 'assets/art/g_$id.png';
}

const goods = <Good>[
  Good('gum', 'لبان', 2, 5),
  Good('lolly', 'مصاصة', 2, 5),
  Good('biscuit', 'بسكوت', 3, 5),
  Good('chips', 'شيبس', 6, 10),
  Good('water', 'مياه', 6, 10),
  Good('seeds', 'لب', 10, 15),
  Good('cola', 'ساقع', 10, 15, needs: 'fridge', cold: true),
  Good('juice', 'عصير', 6, 10, needs: 'fridge', cold: true),
  Good('choco', 'شوكولاتة', 14, 20, needs: 'shelf'),
  Good('tissue', 'مناديل', 6, 10, needs: 'shelf'),
  Good('notebook', 'كراسة وقلم', 10, 15, needs: 'shelf'),
  Good('battery', 'حجارة', 13, 20, needs: 'cards'),
  Good('card', 'كارت شحن', 44, 50, needs: 'cards'),
  Good('tea', 'شاي', 18, 25, needs: 'pantry'),
  Good('sugar', 'سكر', 28, 35, needs: 'pantry'),
  Good('soap', 'صابون', 14, 20, needs: 'pantry'),
  Good('icecream', 'آيس كريم', 13, 20, needs: 'freezer', cold: true),
];

final goodById = {for (final g in goods) g.id: g};

class Upgrade {
  final String id;
  final String name;
  final String what;
  final int price;
  const Upgrade(this.id, this.name, this.what, this.price);
}

const upgrades = <Upgrade>[
  Upgrade('radio', 'راديو قديم', 'الزبون اللي يزعل بيزعل أقل', 120),
  Upgrade('chair', 'كرسي وشمسية', 'الزباين تستنى أكتر قبل ما تمشي', 150),
  Upgrade('shelf', 'رف جديد', 'شوكولاتة ومناديل وكراريس', 200),
  Upgrade('store', 'مخزن ورا الكشك', 'تشيل 20 من كل صنف بدل 10', 220),
  Upgrade('fridge', 'تلاجة ساقع', 'ساقع وعصير', 250),
  Upgrade('sign', 'يافطة منوّرة', 'زبونين زيادة كل يوم', 300),
  Upgrade('cards', 'ماكينة شحن', 'كروت شحن وحجارة', 300),
  Upgrade('pantry', 'رف بقالة', 'شاي وسكر وصابون', 350),
  Upgrade('freezer', 'تلاجة آيس كريم', 'آيس كريم، وفي الحر بيطير', 500),
];

/// Tomorrow's weather or occasion: known the evening before, so the stock can be planned.
class Forecast {
  final String id;
  final String title;
  final String tip;
  final Set<String> wanted;
  final int crowd;
  const Forecast(this.id, this.title, this.tip, this.wanted, this.crowd);
}

const forecasts = <Forecast>[
  Forecast('plain', 'يوم عادي', 'خلي عندك من كل حاجة شوية.', {}, 0),
  Forecast('hot', 'حر نار', 'أي حاجة ساقعة هتطير، والمياه أولهم.', {'water', 'cola', 'juice', 'icecream'}, 1),
  Forecast('match', 'ماتش القمة بالليل', 'زوّد اللب والشيبس والساقع.', {'seeds', 'chips', 'cola', 'water'}, 2),
  Forecast('school', 'أول يوم مدارس', 'العيال هتطلب بسكوت وعصير وكراريس.', {'biscuit', 'juice', 'notebook', 'lolly'}, 2),
  Forecast('rain', 'مطر', 'الرِجل خفيفة، والمناديل والشاي مطلوبين.', {'tissue', 'tea', 'sugar', 'battery'}, -2),
  Forecast('payday', 'أول الشهر', 'الناس قبضت: زباين أكتر، واللي عليه فلوس ممكن يسدد.', {}, 2),
];

/// The kiosk's title, by everything it ever sold.
const ranks = <(int, String)>[
  (0, 'كشك على أد الحال'),
  (800, 'كشك الحارة'),
  (3000, 'أشهر كشك في الشارع'),
  (8000, 'كشك المنطقة كلها'),
  (20000, 'ملك الأكشاك'),
];
