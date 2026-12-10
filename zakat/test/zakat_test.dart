import 'package:flutter_test/flutter_test.dart';
import 'package:zakat/engine/zakat.dart';

void main() {
  const p = Prices(gold24: 400, silver: 5); // per gram, local currency

  test('nisab values', () {
    expect(nisabValue(p, NisabBasis.gold), 85 * 400);
    expect(nisabValue(p, NisabBasis.silver), 595 * 5);
  });

  test('below the gold nisab: nothing is due', () {
    final r = calculate(const Holdings(cash: 30000), p, const ZakatOptions());
    expect(r.due, isFalse);
    expect(r.zakat, 0);
    expect(r.shortOfNisab, 4000);
  });

  test('cash above the nisab: 2.5%', () {
    final r = calculate(const Holdings(cash: 50000, bank: 50000), p, const ZakatOptions());
    expect(r.due, isTrue);
    expect(r.net, 100000);
    expect(r.zakat, closeTo(2500, 1e-9));
  });

  test('silver basis reaches the nisab earlier', () {
    final r = calculate(const Holdings(cash: 5000), p, const ZakatOptions(basis: NisabBasis.silver));
    expect(r.due, isTrue);
    expect(r.zakat, closeTo(125, 1e-9));
  });

  test('gold by karat counts pure gold', () {
    final r = calculate(const Holdings(goldSaved: {21: 100, 18: 40}), p, const ZakatOptions());
    // 100×0.875 + 40×0.75 = 117.5 g pure
    expect(r.goldPureGrams, closeTo(117.5, 1e-9));
    expect(r.parts.single.key, 'gold');
    expect(r.parts.single.value, closeTo(117.5 * 400, 1e-9));
    expect(r.zakat, closeTo(117.5 * 400 * 0.025, 1e-9));
  });

  test('worn jewellery follows the chosen view', () {
    const h = Holdings(goldWorn: {24: 100});
    final counted = calculate(h, p, const ZakatOptions(jewelry: true));
    final exempt = calculate(h, p, const ZakatOptions(jewelry: false));
    expect(counted.zakat, closeTo(1000, 1e-9));
    expect(exempt.zakat, 0);
    expect(exempt.jewelryValue, 40000);
    expect(exempt.jewelryCounted, isFalse);
    expect(exempt.parts, isEmpty);
  });

  test('debts due now are deducted and can drop below the nisab', () {
    final r = calculate(const Holdings(cash: 40000, debts: 10000), p, const ZakatOptions());
    expect(r.net, 30000);
    expect(r.due, isFalse);
    final r2 = calculate(const Holdings(cash: 10000, debts: 50000), p, const ZakatOptions());
    expect(r2.net, 0);
    expect(r2.due, isFalse);
  });

  test('solar year rate', () {
    expect(solarRate, closeTo(0.025767, 1e-5));
    final r = calculate(const Holdings(cash: 100000), p, const ZakatOptions(year: YearType.solar));
    expect(r.zakat, closeTo(100000 * solarRate, 1e-9));
  });

  test('all kinds are added together', () {
    final r = calculate(
      const Holdings(cash: 1000, bank: 2000, deposits: 3000, silver: 100, stocks: 4000, trade: 5000, receivables: 6000, other: 7000, bills: 500),
      p,
      const ZakatOptions(),
    );
    expect(r.assets, 1000 + 2000 + 3000 + 500 + 4000 + 5000 + 6000 + 7000);
    expect(r.deductions, 500);
    expect(r.parts.map((x) => x.key), ['money', 'silver', 'stocks', 'trade', 'receivables', 'other']);
  });

  test('prices from spot', () {
    final q = Prices.fromSpot(xauUsdOz: 3110.35, xagUsdOz: 31.1035, usdToLocal: 3.75);
    expect(q.gold24, closeTo(375, 1e-9));
    expect(q.silver, closeTo(3.75, 1e-9));
  });

  test('json round trip ignores bad values', () {
    const h = Holdings(cash: 10, goldSaved: {21: 5}, goldWorn: {18: 2}, debts: 3);
    final back = Holdings.fromJson(h.toJson());
    expect(back.cash, 10);
    expect(back.goldSaved, {21: 5});
    expect(back.goldWorn, {18: 2});
    expect(back.debts, 3);
    final bad = Holdings.fromJson({'cash': -5, 'bank': 'x', 'gs': {'25': 3, '21': -1}});
    expect(bad.isEmpty, isTrue);
  });

  test('zakat al-fitr', () {
    const f = Fitr(people: 5, perPerson: 25, kgPerPerson: 2.5);
    expect(f.total, 125);
    expect(f.kg, 12.5);
  });
}
