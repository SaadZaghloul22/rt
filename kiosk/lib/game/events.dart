import 'dart:math';

import 'goods.dart';
import 'kiosk.dart';

/// One answer to somebody at the window.
class Choice {
  final String label;
  final bool Function(Kiosk k)? possible;

  /// Changes the kiosk and returns what the visitor says, with their mood.
  final (String, String) Function(Kiosk k) act;
  const Choice(this.label, this.act, {this.possible});
}

/// A visitor who does not want to buy anything.
class Happening {
  final String who;
  final String text;
  final List<Choice> choices;
  const Happening(this.who, this.text, this.choices);
}

/// Builds today's happening, or null when nothing fits.
Happening? drawHappening(Kiosk k, Random rnd) {
  final open = k.openGoods.where((g) => g.id != 'card' && k.room(g.id) >= 4).toList();
  final makers = <Happening? Function()>[
    () {
      if (open.isEmpty) return null;
      final g = open[rnd.nextInt(open.length)];
      final n = min(k.room(g.id), 6), price = max(5, (n * g.buy * .55 / 5).round() * 5);
      return Happening('seller', 'أنا رزق بتاع الجملة. فاضل معايا كرتونة ${g.name} وعاوز أروّح: $n بـ$price جنيه بس.', [
        Choice('هاتها ($price)', possible: (k) => k.money >= price, (k) {
          k.spend(price);
          k.stock[g.id] = k.have(g.id) + n;
          return ('مبروك عليك، دي لقطة!', 'happy');
        }),
        Choice('لأ، شكرًا', (k) => ('براحتك، غيرك ياخدها.', 'ok')),
      ]);
    },
    () {
      final cold = k.openGoods.where((g) => g.cold && k.have(g.id) >= 2).toList();
      if (cold.isEmpty) return null;
      return Happening('sayed', 'الكهربا قطعت في الحارة كلها! إلحق الحاجة الساقعة يا ابني.', [
        Choice('اشتري تلج (15)', possible: (k) => k.money >= 15, (k) {
          k.spend(15);
          return ('تصرّف سليم. أهي رجعت أهي!', 'happy');
        }),
        Choice('هترجع لوحدها', (k) {
          if (rnd.nextBool()) return ('حظك حلو، رجعت في دقيقتين.', 'happy');
          for (final g in cold) {
            k.stock[g.id] = k.have(g.id) ~/ 2;
          }
          return ('ساعة كاملة! نص الساقع باظ يا ابني.', 'angry');
        }),
      ]);
    },
    () => Happening('fathia', 'خلي الكيس ده عندك لحد ما الواد ييجي ياخده يا ضنايا.', [
          Choice('من عينيا يا حاجة', (k) {
            k.feel(3);
            return ('الله يكرمك! الحارة كلها هتعرف إنك أمين.', 'happy');
          }),
          Choice('مفيش مكان والله', (k) {
            k.feel(-1);
            return ('ماشي يا ضنايا، ولا يهمك.', 'ok');
          }),
        ]),
    () => Happening('hamada', 'عمو! الكورة وقعت فوق الكشك!', [
          Choice('خد، وخلّي بالك', (k) {
            k.feel(2);
            return ('إنت أجدع عمو! هنجيب كل العيال يشتروا من عندك.', 'happy');
          }),
          Choice('المرة الجاية هقطعها', (k) {
            k.feel(-2);
            return ('يلا يا عيال، ده بيزعّق.', 'angry');
          }),
        ]),
    () => k.have('biscuit') < 1
        ? null
        : Happening('salma', 'عمو، القطة دي جعانة خالص.. ممكن تاكل حاجة؟', [
            Choice('خدي لها بسكوتة', possible: (k) => k.have('biscuit') > 0, (k) {
              k.stock['biscuit'] = k.have('biscuit') - 1;
              k.feel(3);
              return ('بصّ! بتحبك! هتيجي هنا كل يوم.', 'happy');
            }),
            Choice('مش دلوقتي', (k) => ('حاضر.. يلا يا مشمش.', 'ok')),
          ]),
    () => k.have('notebook') < 2
        ? null
        : Happening('abla', 'بنجمع كراريس لعيال المدرسة اللي مش قادرين. تشارك معانا؟', [
            Choice('خدي كراستين', possible: (k) => k.have('notebook') > 1, (k) {
              k.stock['notebook'] = k.have('notebook') - 2;
              k.feel(6);
              return ('هكتب اسم الكشك على لوحة الشرف!', 'happy');
            }),
            Choice('المرة الجاية', (k) => ('ولا يهمك، الباب مفتوح.', 'ok')),
          ]),
    () => k.day < 5
        ? null
        : Happening('karim', 'وافقوا!! وافقوا عليا! الشربات على حسابي النهارده.', [
            Choice('ألف مبروك يا عريس!', (k) {
              k.earn(20);
              k.feel(2);
              return ('خد دول، وفرّق ساقع على العيال!', 'happy');
            }),
          ]),
    () => Happening('basant', 'الكشك شكله تحفة! ممكن أصوّره للصفحة بتاعتي؟', [
          Choice('اتفضلي', (k) {
            k.extraTomorrow = 2;
            return ('بكرة هتلاقي ناس جاية مخصوص.', 'happy');
          }),
          Choice('لأ، بتكسف', (k) => ('هههه ماشي، براحتك.', 'ok')),
        ]),
    () => Happening('toto', 'معاك فكة 100 يا كبير؟', [
          Choice('معايا، خد', possible: (k) => k.money >= 100, (k) {
            k.feel(1);
            return ('حبيبي! الناس كلها بتقول مفيش.', 'happy');
          }),
          Choice('مفيش فكة', (k) => ('زي كل الأكشاك..', 'ok')),
        ]),
  ];
  makers.shuffle(rnd);
  for (final m in makers) {
    final h = m();
    if (h != null) return h;
  }
  return null;
}

/// What the kiosk can order at night costs money: with none left, the uncle lends some.
const uncleLoan = 100;

bool broke(Kiosk k) => k.money < 20 && k.stock.values.fold<int>(0, (a, b) => a + b) < 5;

int stockValue(Kiosk k) => k.stock.entries.fold(0, (a, e) => a + e.value * goodById[e.key]!.buy);
