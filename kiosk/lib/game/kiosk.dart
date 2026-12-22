import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'events.dart';
import 'goods.dart';
import 'people.dart';

enum Kind { plain, haggle, later, short, pays, talk }

/// What the player has to do now.
enum Turn { order, change, answer, bye }

class Visit {
  final Person who;
  final Kind kind;
  final Map<String, int> order;
  final Happening? talk;

  /// The debt being paid back, or the money a child has.
  final int amount;
  Visit(this.who, this.kind, {Map<String, int>? order, this.talk, this.amount = 0}) : order = order ?? {};
}

class Debt {
  final String who;
  int amount;
  final int day;
  bool reminded;
  Debt(this.who, this.amount, this.day, {this.reminded = false});

  Map<String, dynamic> toJson() => {'who': who, 'amount': amount, 'day': day, 'reminded': reminded};
  static Debt from(Map<String, dynamic> j) => Debt(j['who'] as String, j['amount'] as int, j['day'] as int, reminded: j['reminded'] == true);
}

/// The figures of one day, for the closing sheet.
class DayLog {
  int sales = 0;
  int cost = 0;
  int tips = 0;
  int served = 0;
  int lost = 0;
  int lent = 0;
  int repaid = 0;
  int mistakes = 0;
  int repBefore = 0;
  int get profit => sales - cost + tips - mistakes;
}

const notes = [5, 10, 20, 50, 100];

/// The whole game. The screens only show it and pass taps on.
class Kiosk extends ChangeNotifier {
  static const _key = 'kiosk';
  final SharedPreferences prefs;
  final Random rnd;

  int day = 1;
  int money = 120;
  int rep = 50;
  int lifetime = 0;
  int bestDay = 0;
  int extraTomorrow = 0;
  bool loan = false;
  String forecastId = 'plain';
  final stock = <String, int>{'gum': 5, 'lolly': 5, 'biscuit': 5, 'chips': 5, 'water': 4, 'seeds': 3};
  final owned = <String>{};
  final debts = <Debt>[];

  // The running day; never saved, so a day that was cut short starts again.
  bool open = false;
  DayLog log = DayLog();
  final queue = <Visit>[];
  int visits = 0;
  int gone = 0;
  Visit? now;
  Turn step = Turn.bye;
  String line = '';
  String mood = 'ok';
  double patience = 1;
  final tray = <String, int>{};
  int total = 0;
  int paid = 0;
  final given = <int>[];
  bool _warned = false;
  List<Choice> choices = const [];
  double _bye = 0;

  /// Played by the day screen: bell, item, coin, till, wrong, happy.
  final sounds = <String>[];

  Kiosk(this.prefs, [Random? random]) : rnd = random ?? Random() {
    final raw = prefs.getString(_key);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      day = j['day'] as int;
      money = j['money'] as int;
      rep = j['rep'] as int;
      lifetime = j['lifetime'] as int;
      bestDay = j['bestDay'] as int;
      extraTomorrow = j['extra'] as int? ?? 0;
      loan = j['loan'] == true;
      forecastId = j['forecast'] as String;
      owned.addAll((j['owned'] as List).cast<String>().where((u) => upgrades.any((x) => x.id == u)));
      stock
        ..clear()
        ..addAll({for (final e in (j['stock'] as Map<String, dynamic>).entries) if (goodById.containsKey(e.key)) e.key: e.value as int});
      debts.addAll([
        for (final d in j['debts'] as List)
          if (personById.containsKey((d as Map)['who'])) Debt.from(d.cast<String, dynamic>())
      ]);
    } catch (e) {
      debugPrint('save: $e');
    }
  }

  void save() => prefs.setString(
      _key,
      jsonEncode({
        'day': day, 'money': money, 'rep': rep, 'lifetime': lifetime, 'bestDay': bestDay, 'extra': extraTomorrow, 'loan': loan, //
        'forecast': forecastId, 'owned': owned.toList(), 'stock': stock, 'debts': [for (final d in debts) d.toJson()],
      }));

  // ---------------------------------------------------------------- the kiosk itself

  Forecast get forecast => forecasts.firstWhere((f) => f.id == forecastId, orElse: () => forecasts.first);
  int get capacity => owned.contains('store') ? 20 : 10;
  int have(String id) => stock[id] ?? 0;
  int room(String id) => capacity - have(id);
  List<Good> get openGoods => [for (final g in goods) if (g.needs == null || owned.contains(g.needs)) g];
  double get stars => rep / 20;
  String get rank => ranks.lastWhere((r) => lifetime >= r.$1).$2;
  (int, String)? get nextRank => ranks.where((r) => lifetime < r.$1).firstOrNull;

  void spend(int v) => money -= v;

  void earn(int v) {
    money += v;
    log.tips += v;
  }

  void feel(int v) {
    if (v < 0 && owned.contains('radio')) v = -((-v + 1) ~/ 2);
    rep = (rep + v).clamp(0, 100);
  }

  bool buy(String id, [int n = 1]) {
    final g = goodById[id]!;
    n = min(n, min(room(id), money ~/ g.buy));
    if (n <= 0) return false;
    money -= n * g.buy;
    stock[id] = have(id) + n;
    save();
    notifyListeners();
    return true;
  }

  /// Takes back something bought tonight by mistake, at what it cost.
  bool putBack(String id) {
    if (have(id) <= 0) return false;
    stock[id] = have(id) - 1;
    money += goodById[id]!.buy;
    save();
    notifyListeners();
    return true;
  }

  bool upgrade(Upgrade u) {
    if (owned.contains(u.id) || money < u.price) return false;
    money -= u.price;
    owned.add(u.id);
    for (final g in goods.where((g) => g.needs == u.id)) {
      stock[g.id] = have(g.id) + 2;
    }
    save();
    notifyListeners();
    return true;
  }

  void remind(Debt d) {
    if (d.reminded) return;
    d.reminded = true;
    feel(-1);
    save();
    notifyListeners();
  }

  void forgive(Debt d) {
    debts.remove(d);
    feel(3);
    save();
    notifyListeners();
  }

  void borrow() {
    if (!broke(this)) return;
    money += uncleLoan;
    loan = true;
    save();
    notifyListeners();
  }

  // ---------------------------------------------------------------- the day

  void start() {
    save();
    open = true;
    log = DayLog()..repBefore = rep;
    queue.clear();
    final f = forecast;
    final n = (6 + min(5, day ~/ 2) + rep ~/ 25 + f.crowd + extraTomorrow + (owned.contains('sign') ? 2 : 0)).clamp(4, 18);
    extraTomorrow = 0;
    if (day == 1) {
      queue.addAll([
        Visit(personById['fathia']!, Kind.plain, order: {'biscuit': 1}),
        Visit(personById['hamada']!, Kind.plain, order: {'chips': 1, 'lolly': 1}),
        Visit(personById['hassan']!, Kind.haggle, order: {'biscuit': 2, 'water': 1}),
        Visit(personById['sayed']!, Kind.later, order: {'seeds': 1}),
      ]);
    }
    Person? last;
    while (queue.length < n) {
      final v = _visit(last);
      last = v.who;
      queue.add(v);
    }
    for (final d in debts) {
      var p = personById[d.who]!.honest * .32 + (d.reminded ? .25 * personById[d.who]!.honest + .08 : 0);
      if (f.id == 'payday') p *= 2;
      if (d.day < day && rnd.nextDouble() < p) {
        queue.insert(1 + rnd.nextInt(queue.length), Visit(personById[d.who]!, Kind.pays, amount: d.amount));
      }
    }
    if (day > 1 && rnd.nextDouble() < .75) {
      final h = drawHappening(this, rnd);
      if (h != null) queue.insert(1 + rnd.nextInt(queue.length), Visit(_visitor(h.who), Kind.talk, talk: h));
    }
    visits = queue.length;
    gone = 0;
    now = null;
    _arrive();
  }

  Person _visitor(String id) =>
      personById[id] ?? const Person('seller', 'رزق بتاع الجملة', likes: [], hello: [], asks: [], happy: [], angry: []);

  Visit _visit(Person? last) {
    Person who;
    do {
      who = people[rnd.nextInt(people.length)];
    } while (who == last || who.bulk && day < 4);
    final order = _order(who);
    final sum = _sum(order), r = rnd.nextDouble();
    final calm = forecastId == 'payday' ? .5 : 1.0;
    if (who.kid) {
      return r < .35 && order.length == 1
          ? Visit(who, Kind.short, order: {order.keys.first: 1}, amount: max(2, goodById[order.keys.first]!.sell - (2 + rnd.nextInt(3))))
          : Visit(who, Kind.plain, order: order);
    }
    if (r < who.owes * calm) {
      // Nobody asks for more credit on top of a big debt.
      if (!debts.any((d) => d.who == who.id && d.amount > 60)) return Visit(who, Kind.later, order: order);
    } else if (r < (who.owes + who.haggles) * calm && sum >= 15) {
      return Visit(who, Kind.haggle, order: order);
    }
    return Visit(who, Kind.plain, order: order);
  }

  Map<String, int> _order(Person who) {
    final pool = openGoods, wanted = forecast.wanted;
    double weight(Good g) => (who.likes.contains(g.id) ? 4.0 : 1.0) * (wanted.contains(g.id) ? 3 : 1) * (g.id == 'card' ? .6 : 1);
    final lines = who.kid ? 1 + rnd.nextInt(2) : 1 + rnd.nextInt(day < 3 ? 2 : 3);
    final out = <String, int>{};
    for (var i = 0; i < lines; i++) {
      final rest = pool.where((g) => !out.containsKey(g.id)).toList();
      if (rest.isEmpty) break;
      var x = rnd.nextDouble() * rest.fold<double>(0, (a, g) => a + weight(g));
      var pick = rest.last;
      for (final g in rest) {
        x -= weight(g);
        if (x <= 0) {
          pick = g;
          break;
        }
      }
      out[pick.id] = who.bulk && pick.sell <= 15 ? 3 + rnd.nextInt(3) : (rnd.nextDouble() < .3 && pick.sell < 40 ? 2 : 1);
    }
    return out;
  }

  int _sum(Map<String, int> m) => m.entries.fold(0, (a, e) => a + e.value * goodById[e.key]!.sell);
  T _any<T>(List<T> l) => l[rnd.nextInt(l.length)];

  static String orderText(Map<String, int> order) {
    const words = {2: 'اتنين', 3: 'تلاتة', 4: 'أربعة', 5: 'خمسة'};
    final parts = [for (final e in order.entries) '${e.value == 1 ? '' : '${words[e.value] ?? e.value} '}${goodById[e.key]!.name}'];
    return parts.length == 1 ? parts.first : '${parts.sublist(0, parts.length - 1).join('، ')} و${parts.last}';
  }

  void _arrive() {
    tray.clear();
    given.clear();
    choices = const [];
    paid = total = 0;
    patience = 1;
    mood = 'ok';
    _warned = false;
    if (queue.isEmpty) {
      now = null;
      _close();
      return;
    }
    final v = now = queue.removeAt(0);
    sounds.add('bell');
    switch (v.kind) {
      case Kind.pays:
        step = Turn.answer;
        line = 'خد يا ريس، الـ${v.amount} جنيه اللي عليا في النوتة.';
        mood = 'happy';
        choices = [
          Choice('تسلم، شطبتها', (k) {
            final d = k.debts.where((d) => d.who == v.who.id).firstOrNull;
            if (d != null) {
              k.debts.remove(d);
              k.money += d.amount;
              k.log.repaid += d.amount;
              k.sounds.add('till');
            }
            k.feel(1);
            return ('الحساب يجمع. سلام عليكم.', 'happy');
          })
        ];
      case Kind.talk:
        step = Turn.answer;
        line = v.talk!.text;
        choices = v.talk!.choices;
      default:
        step = Turn.order;
        line = '${_any(v.who.hello)} ${_any(v.who.asks).replaceAll('{x}', orderText(v.order))}';
    }
    notifyListeners();
  }

  /// Time passes; called every frame by the day screen.
  void tick(double dt) {
    final v = now;
    if (v == null) return;
    if (step == Turn.bye) {
      _bye -= dt;
      if (_bye <= 0) {
        gone++;
        _arrive();
      }
      return;
    }
    if (step == Turn.answer || day == 1) return;
    final seconds = (34 + 5 * v.order.length) * v.who.patience * (owned.contains('chair') ? 1.35 : 1);
    patience -= dt / seconds;
    if (patience <= 0) {
      patience = 0;
      log.lost++;
      _leave(_any(v.who.angry), 'angry', -3, sound: 'wrong');
    }
  }

  void _leave(String words, String face, int feeling, {String sound = 'happy'}) {
    line = words;
    mood = face;
    feel(feeling);
    step = Turn.bye;
    choices = const [];
    _bye = 1.7;
    sounds.add(sound);
    notifyListeners();
  }

  /// Skips the goodbye.
  void hurry() {
    if (step == Turn.bye) _bye = 0;
  }

  int free(String id) => have(id) - (tray[id] ?? 0);

  void put(String id) {
    if (step != Turn.order || free(id) <= 0) return;
    tray[id] = (tray[id] ?? 0) + 1;
    sounds.add('item');
    notifyListeners();
  }

  void take(String id) {
    if (step != Turn.order || (tray[id] ?? 0) == 0) return;
    tray[id] = tray[id]! - 1;
    if (tray[id] == 0) tray.remove(id);
    sounds.add('item');
    notifyListeners();
  }

  bool get missing => now != null && now!.order.entries.any((e) => have(e.key) < e.value);

  /// "I do not have that": the customer takes what there is, or goes.
  void sorry() {
    final v = now;
    if (v == null || step != Turn.order || !missing) return;
    for (final id in v.order.keys.toList()) {
      final n = min(v.order[id]!, have(id));
      n == 0 ? v.order.remove(id) : v.order[id] = n;
    }
    if (v.order.isEmpty) {
      log.lost++;
      _leave('طب خلاص، أشوف حد تاني.', 'ok', -1, sound: 'wrong');
      return;
    }
    tray.removeWhere((id, _) => !v.order.containsKey(id));
    for (final id in tray.keys.toList()) {
      tray[id] = min(tray[id]!, v.order[id]!);
    }
    feel(-1);
    line = 'ماشي، هات ${orderText(v.order)} وخلاص.';
    notifyListeners();
  }

  void serve() {
    final v = now;
    if (v == null || step != Turn.order) return;
    if (!mapEquals(tray, v.order)) {
      sounds.add('wrong');
      mood = 'angry';
      if (_warned) feel(-1);
      _warned = true;
      patience = max(.05, patience - .15);
      line = 'لأ، مش كده! أنا قلت ${orderText(v.order)}.';
      notifyListeners();
      return;
    }
    mood = 'ok';
    total = _sum(v.order);
    switch (v.kind) {
      case Kind.haggle:
        _haggle(v);
      case Kind.later:
        _later(v);
      case Kind.short:
        _short(v);
      default:
        _pay(v);
    }
    notifyListeners();
  }

  void _pay(Visit v) {
    step = Turn.change;
    final next = [10, 20, 50, 100, 200].where((n) => n > total).toList();
    final exact = rnd.nextDouble() < .35;
    paid = day == 1 && v.who.id == 'hamada' ? 20 : (exact || next.isEmpty ? total : next[min(next.length - 1, rnd.nextInt(2))]);
    if (day == 1 && v.who.id == 'fathia') paid = total;
    if (paid == total) {
      _sold(total);
      return;
    }
    if (v.who.tips && paid - total <= 10 && rnd.nextDouble() < .55) {
      final tip = paid - total;
      log.tips += tip;
      money += tip;
      _sold(total, words: 'خد $paid، والباقي عشانك.');
      return;
    }
    line = 'اتفضل $paid. الباقي كام؟';
    sounds.add('coin');
  }

  void _haggle(Visit v) {
    step = Turn.answer;
    final off = max(5, (total * .2 / 5).round() * 5), want = total - off;
    line = _any(v.who.bargain).replaceAll('{t}', '$total').replaceAll('{y}', '$want');
    choices = [
      Choice('ماشي، $want عشان خاطرك', (k) {
        k._take(want);
        k.feel(3);
        return (k._any(v.who.happy), 'happy');
      }),
      if (off >= 10)
        Choice('نقسمها: ${total - off ~/ 10 * 5}', (k) {
          k._take(total - off ~/ 10 * 5);
          k.feel(1);
          return ('ماشي يا سيدي، لا ليك ولا ليا.', 'ok');
        }),
      Choice('السعر واحد: $total', (k) {
        if (k.rnd.nextDouble() < .35 + k.rep / 200) {
          k._take(total);
          return ('أمري لله. خد.', 'ok');
        }
        k.log.lost++;
        k.feel(-2);
        return (k._any(v.who.angry), 'angry');
      }),
    ];
  }

  void _later(Visit v) {
    step = Turn.answer;
    line = _any(v.who.later);
    final old = debts.where((d) => d.who == v.who.id).firstOrNull;
    if (old != null) line += ' (${v.who.her ? 'عليها' : 'عليه'} ${old.amount} من قبل كده)';
    choices = [
      Choice('اكتبها على النوتة', (k) {
        k._goodsOut();
        old == null ? k.debts.add(Debt(v.who.id, total, k.day)) : old.amount += total;
        k.log.lent += total;
        k.log.served++;
        k.feel(2);
        return (k._any(v.who.happy), 'happy');
      }),
      Choice('معلش، الدفع كاش', (k) {
        if (k.rnd.nextDouble() < .4) {
          k._take(total);
          return ('طب استنى.. أهم، كانوا في الجيب التاني.', 'ok');
        }
        k.log.lost++;
        k.feel(-2);
        return (k._any(v.who.angry), 'angry');
      }),
    ];
  }

  void _short(Visit v) {
    step = Turn.answer;
    line = 'بس أنا معايا ${v.amount} جنيه بس يا عمو..';
    choices = [
      Choice('خدها يا بطل', (k) {
        k._take(v.amount);
        k.feel(3);
        return (k._any(v.who.happy), 'happy');
      }),
      Choice('كمّل فلوسك وتعالى', (k) {
        k.log.lost++;
        k.feel(-1);
        return (k._any(v.who.angry), 'angry');
      }),
    ];
  }

  void answer(Choice c) {
    if (step != Turn.answer || !(c.possible?.call(this) ?? true)) return;
    final (words, face) = c.act(this);
    _leave(words, face, 0, sound: face == 'angry' ? 'wrong' : 'happy');
  }

  void addNote(int n) {
    if (step != Turn.change || given.length >= 8) return;
    given.add(n);
    sounds.add('coin');
    notifyListeners();
  }

  void dropNote(int i) {
    if (step != Turn.change || i >= given.length) return;
    given.removeAt(i);
    sounds.add('coin');
    notifyListeners();
  }

  int get givenSum => given.fold(0, (a, b) => a + b);

  void giveChange() {
    final v = now;
    if (v == null || step != Turn.change) return;
    final due = paid - total, g = givenSum;
    if (g < due) {
      sounds.add('wrong');
      mood = 'angry';
      patience = max(.05, patience - .15);
      line = g == 0 ? 'والباقي فين يا ريس؟' : 'الباقي ناقص! راجع الحسبة كده.';
      given.clear();
      notifyListeners();
      return;
    }
    if (g > due) {
      final extra = g - due;
      if (rnd.nextDouble() < v.who.honest) {
        _sold(total, words: 'إنت مدّيني $extra زيادة، خد يا ابن الحلال.');
      } else {
        log.mistakes += extra;
        money -= extra;
        _sold(total, words: 'تمام أوي! سلام بقى.. بسرعة.');
      }
      return;
    }
    _sold(total);
  }

  void _goodsOut() {
    for (final e in now!.order.entries) {
      stock[e.key] = have(e.key) - e.value;
      log.cost += e.value * goodById[e.key]!.buy;
    }
  }

  void _take(int amount) {
    _goodsOut();
    money += amount;
    lifetime += amount;
    log.sales += amount;
    log.served++;
    sounds.add('till');
  }

  void _sold(int amount, {String? words}) {
    final fast = patience > .55;
    _take(amount);
    _leave(words ?? _any(now!.who.happy), 'happy', fast ? 2 : 1);
  }

  void _close() {
    open = false;
    if (log.sales + log.tips > bestDay) bestDay = log.sales + log.tips;
    day++;
    final others = forecasts.where((f) => f.id != forecastId && f.id != 'plain').toList();
    forecastId = day < 3 || rnd.nextDouble() < .35 ? 'plain' : _any(others).id;
    sounds.add('close');
    save();
    notifyListeners();
  }

  /// Leaves in the middle of a day: the day starts again from its morning.
  void abandon() {
    final fresh = Kiosk(prefs, rnd);
    day = fresh.day;
    money = fresh.money;
    rep = fresh.rep;
    lifetime = fresh.lifetime;
    extraTomorrow = fresh.extraTomorrow;
    stock
      ..clear()
      ..addAll(fresh.stock);
    debts
      ..clear()
      ..addAll(fresh.debts);
    open = false;
    now = null;
    queue.clear();
    sounds.clear();
    notifyListeners();
  }
}
