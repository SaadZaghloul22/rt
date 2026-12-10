import 'package:flutter_test/flutter_test.dart';
import 'package:zakat/core/format.dart';

void main() {
  test('parseNum reads common ways of typing numbers', () {
    expect(parseNum('1500'), 1500);
    expect(parseNum('1,500'), 1500);
    expect(parseNum('1,500,000'), 1500000);
    expect(parseNum('12,5'), 12.5);
    expect(parseNum('12.5'), 12.5);
    expect(parseNum('1.234.567'), 1234567);
    expect(parseNum('1.234,56'), 1234.56);
    expect(parseNum('1,234.56'), 1234.56);
    expect(parseNum('١٢٣٫٥'), 123.5);
    expect(parseNum('۱۲۳'), 123);
    expect(parseNum('١٬٥٠٠'), 1500);
    expect(parseNum('1 500'), 1500);
    expect(parseNum(''), isNull);
    expect(parseNum('abc'), isNull);
    expect(parseNum('-5'), isNull);
  });

  test('money and plain', () {
    expect(money(1234567.891, 2), '1,234,567.89');
    expect(money(1234.5, 0), '1,235');
    expect(money(12.3456, 3), '12.346');
    expect(plain(0), '');
    expect(plain(12), '12');
    expect(plain(12.5), '12.5');
    expect(plain(0.125), '0.125');
  });

  test('numbers follow the app language', () {
    addTearDown(() => setNumberLang('en'));
    setNumberLang('ar');
    expect(money(1234.5, 2), '1,234.50');
    expect(pctText(0.025), '2.5%');
    expect(pctText(0.025 * 365.2422 / 354.3671), '2.577%');
    expect(gramsText(117.5), '117.5');
    expect(moneyCur(5, 2, 'SAR'), '\u20665.00 SAR\u2069'); // stays "5.00 SAR" in right-to-left text
    expect(westernDigits('١٠ ديسمبر ٨:٢٨'), '10 ديسمبر 8:28');
    setNumberLang('tr');
    expect(money(1234.5, 2), '1.234,50');
    expect(pctText(0.025), '%2,5');
    setNumberLang('id');
    expect(money(1234567, 0), '1.234.567');
    expect(pctText(0.025), '2,5%');
    setNumberLang('fr');
    expect(money(1234.5, 2).replaceAll(RegExp(r'\s'), ' '), '1 234,50');
    expect(pctText(0.025), '2,5\u00a0%');
    expect(gramsText(2.5), '2,5');
    expect(moneyCur(5, 2, 'EUR').replaceAll(RegExp(r'\s'), ' '), '5,00 EUR');
  });
}
