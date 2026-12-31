import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mawarith/engine/frac.dart';
import 'package:mawarith/engine/heirs.dart';
import 'package:mawarith/engine/land.dart';
import 'package:mawarith/engine/solver.dart';
import 'package:mawarith/l10n/strings.dart';
import 'package:mawarith/screens/result_screen.dart';
import 'package:mawarith/services/report.dart';
import 'package:mawarith/services/store_prompts.dart';
import 'package:mawarith/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> loadCairo() async {
  final loader = FontLoader('Cairo');
  for (final f in Directory('assets/fonts').listSync().whereType<File>().where((f) => f.path.contains('Cairo'))) {
    loader.addFont(f.readAsBytes().then((b) => ByteData.view(b.buffer)));
  }
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('24 qirats of any property', () {
    expect(propertyQirats(Frac(1, 8)), (qirat: 3, sahm: 0.0));
    expect(propertyQirats(Frac(7, 16)), (qirat: 10, sahm: 12.0));
    expect(propertyQirats(Frac.one), (qirat: 24, sahm: 0.0));
    expect(propertyQirats(Frac(2, 27)), (qirat: 1, sahm: 18.67));
    // A share a hair under a whole qirat rounds up to it, never to "24 sahm".
    expect(propertyQirats(Frac(9999999, 240000000)), (qirat: 1, sahm: 0.0));
    expect(propertyQirats(Frac(1, 100000)), (qirat: 0, sahm: 0.01));
  });

  test('land in Egyptian units', () {
    final all = landShare(Frac.one, 1, LandUnit.feddan);
    expect(all.metres, closeTo(4200.833, .001));
    expect(all.egyptian, (feddan: 1, qirat: 0, sahm: 0.0));
    final eighth = landShare(Frac(1, 8), 5, LandUnit.feddan);
    expect(eighth.egyptian, (feddan: 0, qirat: 15, sahm: 0.0));
    expect(landShare(Frac.one, 24, LandUnit.qirat).metres, closeTo(all.metres, 1e-6));
    expect(landShare(Frac(1, 3), 10, LandUnit.qirat).egyptian, (feddan: 0, qirat: 3, sahm: 8.0));
    expect(landShare(Frac(1, 4), 2, LandUnit.dunam).metres, 500);
    expect(landShare(Frac(1, 4), 2, LandUnit.dunam).egyptian, isNull);
  });

  test('parts of the land add up to the whole', () {
    for (final school in School.values) {
      final s = Solver.solve({Heir.wife: 2, Heir.daughter: 3, Heir.mother: 1, Heir.fullBrother: 1}, school);
      final sum = s.heirs.fold(0.0, (a, h) => a + landShare(h.share, 735, LandUnit.metre).metres);
      expect(sum, closeTo(735, 1e-6));
    }
  });

  test('without fixed shares the base is the number of heads', () {
    final s = Solver.solve({Heir.son: 1, Heir.daughter: 1}, School.saudi);
    expect((s.statedAsl, s.corrected), (3, false));
    final f = Solver.solve({Heir.wife: 1, Heir.son: 2, Heir.daughter: 1, Heir.mother: 1}, School.saudi);
    expect((f.statedAsl, f.corrected, f.base), (24, true, 120));
  });

  test('the wording', () {
    expect(qiratText('ar', propertyQirats(Frac(7, 16))), '10 قيراط و12 سهم');
    expect(qiratText('ar', propertyQirats(Frac(1, 8))), '3 قيراط');
    expect(qiratText('ar', propertyQirats(Frac(1, 48))), '12 سهم');
    expect(areaText('ar', landShare(Frac(1, 2), 5, LandUnit.feddan)), '2 فدان و12 قيراط');
    expect(areaText('en', landShare(Frac(1, 2), 300, LandUnit.metre)), '150 m²');
  });

  test('every string has both languages', () {
    expect(texts['en']!.keys.toSet(), texts['ar']!.keys.toSet());
  });

  test('the report becomes a PDF, on more pages when needed', () async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await loadCairo();
    final small = Solver.solve({Heir.wife: 1, Heir.son: 1}, School.saudi);
    final a = reportOf('ar', small, const Estate(), reason: (h) => basisText('ar', h));
    expect(a.pageCount, 1);
    final many = {for (final h in Heir.values) if (h.allowedFor(Gender.male)) h: 1};
    for (final lang in ['ar', 'en']) {
      final s = Solver.solve(many, School.egypt);
      final doc = reportOf(lang, s, const Estate(total: 1e9, will: 9e8), land: const Land(area: 12.5, unit: LandUnit.feddan, price: 3000), reason: (h) => basisText(lang, h));
      expect(doc.pageCount, greaterThan(1));
      final bytes = await doc.pdf();
      expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
      expect(latin1.decode(bytes).contains('/Count ${doc.pageCount}'), isTrue);
    }
  });

  test('the rating card comes with the first result and leaves for good', () async {
    SharedPreferences.setMockInitialValues({});
    final before = StorePrompts.cardAfter;
    StorePrompts.cardAfter = 1;
    await StorePrompts.init(await SharedPreferences.getInstance());
    expect(StorePrompts.card.value, isFalse);
    await StorePrompts.success();
    expect(StorePrompts.card.value, isTrue);
    await StorePrompts.closeCard();
    await StorePrompts.success();
    expect(StorePrompts.card.value, isFalse);
    StorePrompts.cardAfter = before;
  });
}
