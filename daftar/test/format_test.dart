import 'package:daftar/core/format.dart';
import 'package:daftar/data/countries.dart';
import 'package:daftar/data/currencies.dart';
import 'package:daftar/data/models.dart';
import 'package:daftar/services/messages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    for (final l in ['ar', 'en', 'ur']) {
      await initializeDateFormatting(l);
    }
  });

  test('amounts typed in any digits and separators', () {
    expect(parseAmount('150'), 150000);
    expect(parseAmount('١٥٠'), 150000);
    expect(parseAmount('12.5'), 12500);
    expect(parseAmount('١٢٫٥'), 12500);
    expect(parseAmount('12,5'), 12500);
    expect(parseAmount('1,250'), 1250000);
    expect(parseAmount('1,250,000.75'), 1250000750);
    expect(parseAmount('3.125', decimals: 3), 3125);
    expect(parseAmount('3.125'), isNull, reason: 'two decimals only');
    expect(parseAmount('7.5', decimals: 0), isNull);
    expect(parseAmount('0'), isNull);
    expect(parseAmount(''), isNull);
    expect(parseAmount('abc'), isNull);
    expect(parseAmount('1.2.3'), isNull);
  });

  test('amount text and edit values', () {
    expect(amountText(1250000), '1,250');
    expect(amountText(1250500), '1,250.50');
    expect(amountText(-75500), '75.50');
    expect(amountText(3125, decimals: 3), '3.125');
    expect(amountText(15000000, decimals: 0), '15,000');
    expect(money(150000, symbol: 'ر.س', lang: 'ar'), '150 ر.س');
    expect(money(150000, symbol: 'SAR', lang: 'en'), 'SAR 150');
    expect(amountInput(12500), '12.5');
    expect(amountInput(12000), '12');
    expect(amountInput(3125, decimals: 3), '3.125');
  });

  test('WhatsApp numbers from local and international forms', () {
    expect(waNumber('0551234567', '966'), '966551234567');
    expect(waNumber('551234567', '966'), '966551234567');
    expect(waNumber('٠٥٥١٢٣٤٥٦٧', '966'), '966551234567');
    expect(waNumber('+20 100 123 4567', '966'), '201001234567');
    expect(waNumber('00971501234567', '966'), '971501234567');
    expect(waNumber('966551234567', '966'), '966551234567');
    expect(waNumber('01001234567', '20'), '201001234567');
    expect(waNumber('0300-1234567', '92'), '923001234567');
    expect(waNumber('', '966'), isNull);
    expect(waNumber('123', '966'), isNull);
    expect(whatsappUri('0551234567', '966', 'مرحبا ١٠٠')!.toString(), startsWith('https://wa.me/966551234567?text=%D9%85'));
  });

  test('search keys ignore hamza forms, diacritics and case', () {
    expect(searchKey('أَحْمَد'), 'احمد');
    expect(searchKey('مؤسسة  النور'), 'موسسه النور');
    expect(searchKey('Sara ALI'), 'sara ali');
    expect(searchKey('علی'), 'علي');
  });

  test('reminder, receipt and statement texts', () {
    final c = Customer(
      id: 1,
      name: 'أبو فهد',
      phone: '0551234567',
      balance: 230500,
      created: 0,
      lastAt: 0,
      due: DateTime(2026, 12, 30).millisecondsSinceEpoch,
    );
    const ar = Messages(lang: 'ar', shop: 'بقالة الخير', symbol: 'ر.س', decimals: 2);
    final r = ar.reminder(c);
    expect(r, contains('أبو فهد'));
    expect(r, contains('230.50 ر.س'));
    expect(r, contains('بقالة الخير'));
    expect(r, contains('30'));

    const custom = Messages(lang: 'en', shop: '', symbol: 'SAR', decimals: 2, template: 'Hi {name}, you owe {amount} to {shop}.');
    expect(custom.reminder(c).split('\n').first, 'Hi أبو فهد, you owe SAR 230.50 to our shop.');

    final e = Entry(id: 1, customerId: 1, kind: EntryKind.payment, amount: 30 * unit, note: 'cash', at: DateTime(2026, 12, 11).millisecondsSinceEpoch, created: 0);
    Customer at(int balance, [Map<String, int> others = const {}]) => Customer(id: 1, name: 'أبو فهد', balance: balance, others: others, created: 0, lastAt: 0);
    final receipt = ar.receipt(at(200500), e);
    expect(receipt, contains('30 ر.س'));
    expect(receipt, contains('200.50 ر.س'));
    expect(ar.receipt(at(0), e), contains('مسدَّد'));

    final entries = [
      Entry(id: 1, customerId: 1, kind: EntryKind.credit, amount: 260500, note: 'شهر 11', at: DateTime(2026, 11, 2).millisecondsSinceEpoch, created: 0),
      e,
    ];
    final st = ar.statement(c, entries, totals: {'': (260500, 30000)}, total: 2, now: DateTime(2026, 12, 12));
    expect(st, contains('كشف حساب: أبو فهد'));
    expect(st, contains('+260.50 ر.س'));
    expect(st, contains('−30 ر.س'));
    expect(st, contains('الرصيد المستحق: 230.50 ر.س'));
    expect(st, isNot(contains('آخر')));
    final long = ar.statement(c, entries, totals: {'': (1, 1)}, total: 80);
    expect(long, contains('(آخر 2 حركة)'));
  });

  test('currencies have distinct marks and custom units keep their name', () {
    expect(currencyOf('USD').symbol('ar'), r'$');
    expect(currencyOf('YER').symbol('ar'), 'ر.ي');
    // In Urdu both would read "ریال", so the code is shown instead.
    expect(currencyOf('YER').symbol('ur'), 'YER');
    expect(currencyOf('PKR').symbol('ur'), 'روپے');
    expect(currencyOf('KWD').decimals, 3);
    expect(currencyOf('ZZZ').symbol('ar'), 'ZZZ');
    expect(customCurrency('  جرام   ذهب '), '#جرام ذهب');
    expect(customCurrency(' # '), isNull);
    expect(currencyOf('#جرام ذهب').symbol('en'), 'جرام ذهب');
    for (final l in ['ar', 'en', 'ur']) {
      final marks = [for (final c in countries) currencyOf(c.currency).symbol(l)];
      expect(marks.toSet().length, marks.length, reason: l);
      final names = {for (final c in countries) currencyOf(c.currency).name(l)};
      expect(names.length, countries.length, reason: l);
      expect(names.where((n) => RegExp(r'^[A-Z]{3}\$').hasMatch(n)), isEmpty, reason: l);
    }
  });

  test('messages with several currencies', () {
    const ar = Messages(lang: 'ar', shop: 'بقالة الخير', symbol: 'ر.س', decimals: 2);
    const c = Customer(id: 1, name: 'سعيد', balance: 500000, others: {'EUR': -3000, 'USD': 20500}, created: 0, lastAt: 0);
    // Only what is owed is asked for.
    expect(ar.reminder(c), contains(r'500 ر.س و20.50 $'));
    expect(ar.reminder(c), isNot(contains('€')));
    final e = Entry(id: 1, customerId: 1, kind: EntryKind.credit, amount: 20500, currency: 'USD', at: DateTime(2026, 12, 11).millisecondsSinceEpoch, created: 0);
    final receipt = ar.receipt(c, e).split('\n');
    expect(receipt[1], contains(r'20.50 $'));
    expect(receipt[2], r'رصيدك الحالي: 20.50 $');
    expect(receipt, contains('رصيدك الحالي: 500 ر.س'));
    expect(receipt, contains('رصيدك لدينا: 3 €'));
    final st = ar.statement(c, [e], totals: const {'': (500000, 0), 'EUR': (0, 3000), 'USD': (20500, 0)}, total: 3, now: DateTime(2026, 12, 12));
    expect(st, contains(r'+20.50 $'));
    expect(st, contains('الرصيد المستحق: 500 ر.س'));
    expect(st, contains(r'الرصيد المستحق: 20.50 $'));
    expect(st, contains('رصيدك لدينا: 3 €'));
  });
}
