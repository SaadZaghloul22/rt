// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:daftar/core/format.dart';
import 'package:daftar/data/ledger_db.dart';
import 'package:daftar/data/models.dart';
import 'package:daftar/l10n/strings.dart' show appLangs;
import 'package:daftar/main.dart';
import 'package:daftar/screens/bulk_screen.dart';
import 'package:daftar/screens/customer_form.dart';
import 'package:daftar/screens/customer_screen.dart';
import 'package:daftar/screens/entry_sheet.dart';
import 'package:daftar/screens/paper_screen.dart';
import 'package:daftar/screens/reports_screen.dart';
import 'package:daftar/screens/round_screen.dart';
import 'package:daftar/screens/settings_screen.dart';
import 'package:daftar/services/documents.dart';
import 'package:daftar/services/store_prompts.dart';
import 'package:daftar/state/app_state.dart';
import 'package:daftar/state/ledger.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
  }
  await cairo.load();
  await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

const countryOf = {'ar': 'SA', 'en': 'AE', 'ur': 'PK'};
const noteOf = {'ar': 'كرتون ماء وخبز', 'en': 'Water carton and bread', 'ur': 'پانی کا کارٹن اور ڈبل روٹی'};
const shopOf = {'ar': 'بقالة الخير', 'en': 'Al Noor Grocery', 'ur': 'مدینہ جنرل اسٹور'};

const infoOf = {'ar': '0551234567 • الرياض، حي النخيل', 'en': '+971 50 123 4567 • Al Rigga, Dubai', 'ur': '0300 1234567 • ماڈل ٹاؤن، لاہور'};
const itemsOf = {
  'ar': [('أرز بسمتي ٥ كجم', '2', '42.5'), ('زيت دوار الشمس', '1', '18.75'), ('سكر', '3', '6')],
  'en': [('Basmati rice 5 kg', '2', '42.5'), ('Sunflower oil', '1', '18.75'), ('Sugar', '3', '6')],
  'ur': [('باسمتی چاول 5 کلو', '2', '1850'), ('سورج مکھی کا تیل', '1', '560'), ('چینی', '3', '150')],
};
const bulkOf = {
  'ar': 'عملاءنا الكرام، المحل مغلق غدًا الجمعة ونعود يوم السبت الساعة ٨ صباحًا بإذن الله.',
  'en': 'Dear customers, we are closed tomorrow and back on Saturday at 8 am.',
  'ur': 'معزز گاہک، کل جمعہ کو دکان بند رہے گی، ہفتے کو صبح 8 بجے کھلے گی۔',
};

/// Amounts are written in riyals and scaled for rupees.
const scale = {'ar': 1, 'en': 1, 'ur': 75};

/// (name, phone, entries as (days ago, credit?, amount, note), due in days or null)
const people = {
  'ar': [
    ('أبو فهد العتيبي', '0551234567', [(40, true, 320.0, 'مقاضي الشهر'), (21, false, 200.0, 'نقدًا'), (9, true, 185.5, 'أرز وزيت وسكر'), (2, true, 64.0, 'خبز وحليب')], 7),
    ('مطعم الريان', '0503344556', [(30, true, 1450.0, 'خضار وبيض'), (12, false, 1000.0, 'تحويل بنكي'), (4, true, 620.0, 'دجاج مجمد')], -3),
    ('أم خالد', '0569876543', [(15, true, 96.0, 'مستلزمات مدرسة'), (1, true, 38.0, 'فواكه')], null),
    ('سالم الدوسري', '0541112233', [(25, true, 210.0, 'كرتون ماء وعصير'), (6, false, 210.0, 'سداد كامل')], null),
    ('محمد القحطاني', '0598765432', [(18, true, 455.0, 'مقاضي'), (3, false, 150.0, 'نقدًا')], 10),
    ('عبدالله الشهري', '0532223344', [(50, true, 130.0, ''), (8, true, 75.0, 'غاز')], -6),
    ('فيصل الحربي', '', [(11, true, 52.0, 'سجائر ومشروبات'), (10, false, 80.0, 'مقدمًا')], null),
  ],
  'en': [
    ('Ahmed Khan', '0501234567', [(40, true, 320.0, 'Monthly groceries'), (21, false, 200.0, 'Cash'), (9, true, 185.5, 'Rice, oil, sugar'), (2, true, 64.0, 'Bread and milk')], 7),
    ('Grand Café', '0553344556', [(30, true, 1450.0, 'Vegetables and eggs'), (12, false, 1000.0, 'Bank transfer'), (4, true, 620.0, 'Frozen chicken')], -3),
    ('Maria Santos', '0529876543', [(15, true, 96.0, 'School supplies'), (1, true, 38.0, 'Fruit')], null),
    ('Ravi Kumar', '0561112233', [(25, true, 210.0, 'Water cartons'), (6, false, 210.0, 'Paid in full')], null),
    ('Fatima Ali', '0548765432', [(18, true, 455.0, 'Groceries'), (3, false, 150.0, 'Cash')], 10),
    ('John Peter', '0582223344', [(50, true, 130.0, ''), (8, true, 75.0, 'Gas cylinder')], -6),
    ('Hassan Yousef', '', [(11, true, 52.0, 'Drinks'), (10, false, 80.0, 'Advance')], null),
  ],
  'ur': [
    ('محمد اسلم', '03001234567', [(40, true, 320.0, 'مہینے کا سودا'), (21, false, 200.0, 'نقد'), (9, true, 185.5, 'چاول، تیل، چینی'), (2, true, 64.0, 'ڈبل روٹی اور دودھ')], 7),
    ('بلال ٹی اسٹال', '03213344556', [(30, true, 1450.0, 'دودھ اور چینی'), (12, false, 1000.0, 'بینک ٹرانسفر'), (4, true, 620.0, 'پتی اور بسکٹ')], -3),
    ('ثناء بی بی', '03339876543', [(15, true, 96.0, 'اسکول کا سامان'), (1, true, 38.0, 'پھل')], null),
    ('راشد محمود', '03451112233', [(25, true, 210.0, 'پانی کے کارٹن'), (6, false, 210.0, 'پوری ادائیگی')], null),
    ('شاہد اقبال', '03128765432', [(18, true, 455.0, 'سودا'), (3, false, 150.0, 'نقد')], 10),
    ('عمران خان', '03012223344', [(50, true, 130.0, ''), (8, true, 75.0, 'گیس')], -6),
    ('نعیم احمد', '', [(11, true, 52.0, 'مشروبات'), (10, false, 80.0, 'پیشگی')], null),
  ],
};

const suppliersOf = {
  'ar': [
    ('مؤسسة النور للتجارة', '0551002003', [(33, true, 2400.0, 'بضاعة الشهر'), (18, false, 1500.0, 'تحويل بنكي'), (3, true, 860.0, 'فاتورة 1254')], 1),
    ('مخبز السنابل', '0533004005', [(6, true, 180.0, 'خبز الأسبوع'), (1, true, 45.0, '')], 5),
    ('شركة الألبان المتحدة', '', [(20, true, 620.0, 'حليب ولبن'), (5, false, 620.0, 'نقدًا')], null),
    ('توزيع المياه', '0544556677', [(12, true, 240.0, '40 كرتون ماء')], -2),
  ],
  'en': [
    ('Al Noor Trading', '0551002003', [(33, true, 2400.0, 'Monthly stock'), (18, false, 1500.0, 'Bank transfer'), (3, true, 860.0, 'Invoice 1254')], 1),
    ('Golden Bakery', '0533004005', [(6, true, 180.0, 'Bread for the week'), (1, true, 45.0, '')], 5),
    ('United Dairy', '', [(20, true, 620.0, 'Milk and yoghurt'), (5, false, 620.0, 'Cash')], null),
    ('Water Delivery', '0544556677', [(12, true, 240.0, '40 cartons of water')], -2),
  ],
  'ur': [
    ('النور ٹریڈرز', '03001002003', [(33, true, 2400.0, 'مہینے کا مال'), (18, false, 1500.0, 'بینک ٹرانسفر'), (3, true, 860.0, 'بل 1254')], 1),
    ('گولڈن بیکری', '03213004005', [(6, true, 180.0, 'ہفتے کی ڈبل روٹی'), (1, true, 45.0, '')], 5),
    ('یونائیٹڈ ڈیری', '', [(20, true, 620.0, 'دودھ اور دہی'), (5, false, 620.0, 'نقد')], null),
    ('پانی سپلائی', '03444556677', [(12, true, 240.0, 'پانی کے 40 کارٹن')], -2),
  ],
};

Future<void> fill(LedgerDb db, String lang) async {
  await fillSide(db, lang, people[lang]!, Side.customer);
  await fillSide(db, lang, suppliersOf[lang]!, Side.supplier);
}

Future<void> fillSide(LedgerDb db, String lang, List<(String, String, List<(int, bool, double, String)>, int?)> accounts, Side side) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day, 18);
  for (final (name, phone, entries, due) in accounts) {
    final first = today.subtract(Duration(days: entries.first.$1 + 1)).millisecondsSinceEpoch;
    final id = await db.addCustomer(side: side, name: name, phone: phone, now: first);
    for (final (days, credit, amount, note) in entries) {
      await db.addEntry(
        customerId: id,
        kind: credit ? EntryKind.credit : EntryKind.payment,
        amount: scale[lang]! == 1 ? (amount * unit).round() : (amount * scale[lang]!).round() * unit,
        note: note,
        at: today.subtract(Duration(days: days, hours: days % 5)).millisecondsSinceEpoch,
      );
    }
    final c = (await db.customer(id))!;
    if (due != null && c.owes) await db.setDue(id, dayStart(now).add(Duration(days: due)).millisecondsSinceEpoch);
  }
}

void main() {
  const size = Size(412, 915);
  const ratio = 2.625;
  final shotKey = GlobalKey();

  Future<void> settle(WidgetTester t, [int ms = 900]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t, 500);
    await t.runAsync(() async {
      final ro = shotKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: ratio);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('screenshots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('screenshots', (tester) async {
    for (final l in appLangs) {
      await initializeDateFormatting(l);
    }
    await loadFonts();
    sqfliteFfiInit();
    // Real shadows, not the solid outlines tests draw by default.
    debugDisableShadows = false;
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);

    for (final lang in appLangs) {
      SharedPreferences.setMockInitialValues({
        'lang': lang,
        'country': countryOf[lang]!,
        'shop': shopOf[lang]!,
        'shop_info': infoOf[lang]!,
        'bulk_text': bulkOf[lang]!,
        'theme': 1,
        'backup_at': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
      });
      final app = AppState(await SharedPreferences.getInstance());
      final db = await LedgerDb.open(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
      await fill(db, lang);
      final ledger = Ledger(db);
      await ledger.refresh();
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: DaftarRoot(app: app, ledger: ledger, checkUpdates: false)));
      await settle(tester);
      final p = '${lang}_';
      await shot(tester, '${p}01_home');

      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      final top = (await db.customers(sort: CustomerSort.recent)).firstWhere((c) => c.balance > 300 * scale[lang]! * unit);
      nav.push(MaterialPageRoute(builder: (_) => CustomerScreen(id: top.id)));
      await settle(tester);
      await shot(tester, '${p}02_customer');

      final ctx = tester.element(find.byType(CustomerScreen));
      final fresh = (await db.customer(top.id))!;
      showEntrySheet(ctx, customer: fresh, kind: EntryKind.credit);
      await settle(tester);
      await tester.enterText(find.byKey(const Key('amount')), lang == 'ur' ? '2450' : '42.75');
      await tester.enterText(find.byKey(const Key('note')), noteOf[lang]!);
      await tester.tap(find.byKey(const Key('due-week')));
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await shot(tester, '${p}03_credit');
      nav.pop();
      await settle(tester);

      final ctx2 = tester.element(find.byType(CustomerScreen));
      showEntrySheet(ctx2, customer: fresh, kind: EntryKind.payment);
      await settle(tester);
      await tester.tap(find.byKey(const Key('pay-all')));
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await shot(tester, '${p}04_payment');
      nav.pop();
      await settle(tester);

      final ctx3 = tester.element(find.byType(CustomerScreen));
      showEntrySheet(ctx3, customer: fresh, kind: EntryKind.credit);
      await settle(tester);
      await tester.tap(find.byKey(const Key('items-open')));
      await settle(tester);
      for (final (i, (name, qty, price)) in itemsOf[lang]!.indexed) {
        if (i > 0) {
          await tester.ensureVisible(find.byKey(const Key('item-add')));
          await tester.tap(find.byKey(const Key('item-add')));
          await settle(tester);
        }
        await tester.enterText(find.byKey(Key('item-name-$i')), name);
        await tester.enterText(find.byKey(Key('item-qty-$i')), qty);
        await tester.enterText(find.byKey(Key('item-price-$i')), price);
        await settle(tester, 300);
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await tester.drag(find.byKey(const Key('amount')), const Offset(0, 400));
      await settle(tester);
      await shot(tester, '${p}09_items');
      await tester.ensureVisible(find.byKey(const Key('save-entry')));
      await tester.tap(find.byKey(const Key('save-entry')));
      await settle(tester, 1500);

      final ctx4 = tester.element(find.byType(CustomerScreen));
      final now2 = (await db.customer(top.id))!;
      final sold = (await db.allEntries(top.id)).last;
      final docs = documentsOf(ctx4);
      final invoice = docs.invoice(now2, sold, after: await db.balanceAfter(sold));
      nav.push(MaterialPageRoute(builder: (_) => PaperScreen(invoice)));
      await settle(tester);
      ScaffoldMessenger.of(ctx4).hideCurrentSnackBar();
      await settle(tester);
      await shot(tester, '${p}10_invoice');
      nav.pop();
      await settle(tester);
      final statement = docs.statement(now2, await db.allEntries(top.id, limit: Documents.maxStatement), totals: await db.customerTotals(top.id), total: await db.countEntries(top.id));
      nav.push(MaterialPageRoute(builder: (_) => PaperScreen(statement)));
      await settle(tester);
      await shot(tester, '${p}11_statement');
      nav.pop();
      await settle(tester);
      await tester.runAsync(() async {
        File('screenshots/${p}invoice.pdf').writeAsBytesSync(await invoice.pdf());
        File('screenshots/${p}statement.pdf').writeAsBytesSync(await statement.pdf());
        File('screenshots/${p}invoice_share.png').writeAsBytesSync(await invoice.png(0));
      });
      nav.pop();
      await settle(tester);

      nav.push(MaterialPageRoute(builder: (_) => const BulkScreen()));
      await settle(tester);
      await shot(tester, '${p}12_remind_all');
      await tester.tap(find.byKey(const Key('tab-all')));
      await settle(tester);
      await shot(tester, '${p}13_one_message');
      nav.pop();
      await settle(tester);
      final msgs = docs.msgs;
      nav.push(MaterialPageRoute(builder: (_) => RoundScreen(customers: [now2, now2], message: msgs.reminder, open: (_) async => true)));
      await settle(tester);
      await shot(tester, '${p}14_round');
      nav.pop();
      await settle(tester);

      nav.push(MaterialPageRoute(builder: (_) => const ReportsScreen()));
      await settle(tester);
      await shot(tester, '${p}05_reports');
      nav.pop();
      await settle(tester);

      nav.push(MaterialPageRoute(builder: (_) => const CustomerForm()));
      await settle(tester);
      await tester.enterText(find.byKey(const Key('name')), people[lang]![2].$1);
      await tester.enterText(find.byKey(const Key('phone')), people[lang]![2].$2);
      await tester.enterText(find.byKey(const Key('opening')), lang == 'ur' ? '7500' : '150');
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await shot(tester, '${p}06_new_customer');
      nav.pop();
      await settle(tester);

      nav.push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
      await settle(tester);
      await shot(tester, '${p}07_settings');
      nav.pop();
      await settle(tester);

      // what the shop owes
      await tester.tap(find.byKey(const Key('side_suppliers')));
      await settle(tester);
      await shot(tester, '${p}15_suppliers');
      final owedTo = (await db.customers(side: Side.supplier, sort: CustomerSort.highest)).first;
      nav.push(MaterialPageRoute(builder: (_) => CustomerScreen(id: owedTo.id)));
      await settle(tester);
      await shot(tester, '${p}16_supplier');
      await tester.tap(find.byKey(const Key('set-due')));
      await settle(tester);
      await shot(tester, '${p}17_due');
      nav.pop();
      await settle(tester);
      showEntrySheet(tester.element(find.byType(CustomerScreen)), customer: owedTo, kind: EntryKind.credit);
      await settle(tester);
      await tester.enterText(find.byKey(const Key('amount')), lang == 'ur' ? '18500' : '1250');
      await tester.tap(find.byKey(const Key('due-month')));
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await shot(tester, '${p}18_bought');
      nav.pop();
      await settle(tester);
      final paidEntry = (await db.allEntries(owedTo.id)).firstWhere((e) => e.kind == EntryKind.payment);
      nav.push(MaterialPageRoute(builder: (_) => PaperScreen(docs.invoice(owedTo, paidEntry, after: owedTo.balance))));
      await settle(tester);
      await shot(tester, '${p}19_voucher');
      nav.pop();
      await settle(tester);
      nav.pop();
      await settle(tester);
      nav.push(MaterialPageRoute(builder: (_) => const ReportsScreen(side: Side.supplier)));
      await settle(tester);
      await shot(tester, '${p}20_reports');
      nav.pop();
      await settle(tester);
      await tester.tap(find.byKey(const Key('side_customers')));
      await settle(tester);

      await app.setTheme(2);
      await settle(tester);
      await shot(tester, '${p}08_home_dark');

      await tester.pumpWidget(const SizedBox());
      await settle(tester, 300);
      await db.close();
    }
    // Other currencies and the question card, in Arabic and Urdu.
    for (final lang in ['ar', 'ur']) {
      SharedPreferences.setMockInitialValues({
        'lang': lang,
        'country': 'YE',
        'shop': shopOf[lang]!,
        'theme': 1,
        'currencies': ['SAR', 'USD'],
        'backup_at': DateTime.now().toIso8601String(),
      });
      final app = AppState(await SharedPreferences.getInstance());
      final db = await LedgerDb.open(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
      final at = DateTime.now().subtract(const Duration(days: 2)).millisecondsSinceEpoch;
      final ids = <int>[];
      for (final (i, row) in [
        [('', 45000, true), ('SAR', 350, true), ('USD', 120, true), ('USD', 50, false)],
        [('SAR', 900, true)],
        [('', 18000, true), ('USD', 30, false)],
        [('', 7500, true)],
        [('USD', 40, true), ('USD', 40, false)],
      ].indexed) {
        final p = people[lang]![i];
        final id = await db.addCustomer(name: p.$1, phone: p.$2, now: at);
        ids.add(id);
        for (final (j, (cur, v, credit)) in row.indexed) {
          await db.addEntry(
            customerId: id,
            kind: credit ? EntryKind.credit : EntryKind.payment,
            amount: v * unit,
            currency: cur,
            note: p.$3.first.$4,
            at: at + i * 60000 + j * 1000,
          );
        }
      }
      final ledger = Ledger(db);
      await ledger.refresh();
      StorePrompts.ask.value = true;
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: DaftarRoot(app: app, ledger: ledger, checkUpdates: false)));
      await settle(tester);
      final p = 'cur_${lang}_';
      await shot(tester, '${p}1_home');
      await tester.tap(find.byKey(const Key('ask-open')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('ask_suppliers')));
      await shot(tester, '${p}2_ask');
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.pop();
      await settle(tester);
      nav.push(MaterialPageRoute(builder: (_) => CustomerScreen(id: ids.first)));
      await settle(tester);
      await shot(tester, '${p}3_customer');
      showEntrySheet(tester.element(find.byType(CustomerScreen)), customer: (await db.customer(ids.first))!, kind: EntryKind.payment, currency: 'USD');
      await settle(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await shot(tester, '${p}4_payment');
      await tester.tap(find.byKey(const Key('add-currency')));
      await settle(tester);
      await shot(tester, '${p}5_picker');
      nav.pop();
      await settle(tester);
      nav.pop();
      await settle(tester);
      nav.pop();
      await settle(tester);
      nav.push(MaterialPageRoute(builder: (_) => const ReportsScreen()));
      await settle(tester);
      await shot(tester, '${p}6_reports');
      nav.pop();
      await settle(tester);
      StorePrompts.ask.value = false;
      await tester.pumpWidget(const SizedBox());
      await settle(tester, 300);
      await db.close();
    }
    // Yemen store page: Yemeni rial first, with Saudi riyal and dollar accounts.
    {
      SharedPreferences.setMockInitialValues({
        'lang': 'ar',
        'country': 'YE',
        'shop': 'بقالة الأمل',
        'theme': 1,
        'currencies': ['SAR', 'USD'],
        'backup_at': DateTime.now().toIso8601String(),
      });
      final app = AppState(await SharedPreferences.getInstance());
      final db = await LedgerDb.open(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 18);
      final ids = <int>[];
      for (final (name, phone, rows, due) in <(String, String, List<(int, String, int, bool, String)>, int?)>[
        ('مطعم السعادة', '771234567', [(16, '', 96000, true, 'خضار وبيض'), (9, 'SAR', 420, true, 'دجاج مجمد'), (3, '', 60000, false, 'نقدًا')], -2),
        ('أم عمار', '733456789', [(8, '', 14500, true, 'حليب وسكر'), (1, '', 6000, true, 'خبز وفواكه')], null),
        ('ياسر الحداد', '712345678', [(12, 'USD', 80, true, 'بضاعة'), (5, 'USD', 80, false, 'سداد كامل')], null),
        ('محمد الحداد', '775556677', [(10, 'USD', 150, true, 'بضاعة بالجملة'), (4, 'USD', 50, false, 'حوالة'), (2, '', 22000, true, 'زيت وأرز')], 6),
        ('أبو ناصر', '737778899', [(14, '', 85000, true, 'مصاريف الشهر'), (7, 'SAR', 300, true, 'أدوات منزلية'), (6, '', 40000, false, 'نقدًا'), (0, '', 12500, true, 'دقيق وسكر')], 7),
      ]) {
        final id = await db.addCustomer(name: name, phone: phone, now: today.subtract(const Duration(days: 20)).millisecondsSinceEpoch);
        ids.add(id);
        for (final (days, cur, v, credit, note) in rows) {
          await db.addEntry(
            customerId: id,
            kind: credit ? EntryKind.credit : EntryKind.payment,
            amount: v * unit,
            currency: cur,
            note: note,
            at: today.subtract(Duration(days: days)).millisecondsSinceEpoch,
          );
        }
        if (due != null) await db.setDue(id, dayStart(now).add(Duration(days: due)).millisecondsSinceEpoch);
      }
      final ledger = Ledger(db);
      await ledger.refresh();
      StorePrompts.ask.value = false;
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: DaftarRoot(app: app, ledger: ledger, checkUpdates: false)));
      await settle(tester);
      await shot(tester, 'ye_1_home');
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(MaterialPageRoute(builder: (_) => CustomerScreen(id: ids.last)));
      await settle(tester);
      await shot(tester, 'ye_2_customer');
      showEntrySheet(tester.element(find.byType(CustomerScreen)), customer: (await db.customer(ids.last))!, kind: EntryKind.credit, currency: 'SAR');
      await settle(tester);
      await tester.enterText(find.byKey(const Key('amount')), '120');
      await tester.enterText(find.byKey(const Key('note')), 'أدوات منزلية');
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await shot(tester, 'ye_3_credit');
      nav.pop();
      await settle(tester);
      nav.pop();
      await settle(tester);
      nav.push(MaterialPageRoute(builder: (_) => const ReportsScreen()));
      await settle(tester);
      await shot(tester, 'ye_4_reports');
      nav.pop();
      await settle(tester);
      nav.push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
      await settle(tester);
      await shot(tester, 'ye_5_settings');
      nav.pop();
      await settle(tester);
      await tester.pumpWidget(const SizedBox());
      await settle(tester, 300);
      await db.close();
    }
    // The test binding checks that debug paint flags are back to their defaults.
    debugDisableShadows = true;
  });
}
