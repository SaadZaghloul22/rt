import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remote/data/brands.dart';
import 'package:remote/ir/codes.dart';
import 'package:remote/ir/ir.dart';
import 'package:remote/main.dart';
import 'package:remote/store/remotes.dart';
import 'package:shared_preferences/shared_preferences.dart';

late Codes codes;
final sent = <(int, List<int>)>[];

Codes readCodes() {
  List<int> open(String f) => gzip.decode(File('assets/data/$f').readAsBytesSync());
  return Codes.parse(Uint8List.fromList(open('signals.gz')), jsonDecode(utf8.decode(open('codes.gz'))) as Map<String, dynamic>);
}

Future<Remotes> start(WidgetTester t, {Size size = const Size(360, 640), double text = 1, List<SavedRemote> saved = const []}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'remotes': jsonEncode([for (final r in saved) r.toJson()])});
  final remotes = Remotes(await SharedPreferences.getInstance(), codes);
  await t.pumpWidget(RemoteApp(remotes: remotes, checkUpdates: false));
  await t.pumpAndSettle();
  return remotes;
}

Future<void> tapKey(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  for (var i = 0; i < 25 && f.hitTestable().evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).last, const Offset(0, -110));
    await t.pumpAndSettle();
  }
  await t.tap(f);
  await t.pump(const Duration(milliseconds: 60));
  await t.pumpAndSettle();
}

SavedRemote saved(Kind kind, String brand, String code, {String id = '1', AcState ac = const AcState()}) =>
    SavedRemote(id: id, kind: kind, brand: brand, name: '${kind.label} ${brandName(brand)}', code: code, ac: ac);

void main() {
  setUpAll(() async {
    codes = readCodes();
    final font = FontLoader('Cairo');
    for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
      font.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
    }
    await font.load();
  });

  setUp(() {
    sent.clear();
    Ir.available.value = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('ir'), (call) async {
      if (call.method == 'has') return true;
      final a = call.arguments as Map;
      sent.add((a['freq'] as int, List<int>.from(a['pattern'] as List)));
      return true;
    });
  });

  group('signals', () {
    test('every signal is something a phone accepts', () {
      expect(codes.count, greaterThan(10000));
      for (var i = 0; i < codes.count; i++) {
        final s = codes.signal(i);
        expect(s.freq, inInclusiveRange(30000, 60000), reason: '$i');
        expect(s.pattern.length.isEven, isTrue, reason: '$i');
        expect(s.pattern.every((d) => d > 0), isTrue, reason: '$i');
        // ConsumerIrManager refuses two seconds or more.
        expect(s.pattern.fold<int>(0, (a, b) => a + b), lessThan(2000000), reason: '$i');
      }
    });

    test('a Samsung power key decodes to address 7, command 2', () {
      final all = {for (final r in codes.remotes['tv']!['Samsung']!) r['power']!.first};
      int? value(Signal s) {
        if (s.pattern.length != 68 || (s.pattern[0] - 4500).abs() > 200) return null;
        var v = 0;
        for (var i = 0; i < 32; i++) {
          if (s.pattern[3 + 2 * i] > 1000) v |= 1 << i;
        }
        return v;
      }

      expect(all.map((i) => value(codes.signal(i))), contains(0x07 | 0x07 << 8 | 0x02 << 16 | 0xFD << 24));
    });

    test('codes point at real signals and hold the buttons the app needs', () {
      for (final cat in codes.remotes.values) {
        for (final sets in cat.values) {
          for (final b in sets) {
            expect(b['power'], isNotNull);
            expect(b.values.expand((v) => v).every((i) => i >= 0 && i < codes.count), isTrue);
          }
        }
      }
      for (final a in codes.ac.values) {
        expect(a.on.length, 132, reason: a.id);
        expect(a.start.length, 132, reason: a.id);
      }
    });

    test('every air conditioner tells 16 from 30, on from off, and cooling from heating', () {
      for (final a in codes.ac.values) {
        List<int> p(AcState s, {bool starting = false}) => codes.signal(codes.acSignal(a, s.key, starting: starting)).pattern;
        const cool = AcState(on: true, temp: 18), warm = AcState(on: true, temp: 28), heat = AcState(on: true, temp: 28, mode: AcMode.heat);
        expect(p(cool), isNot(p(warm)), reason: a.id);
        if (a.modes.contains('H')) expect(p(warm), isNot(p(heat)), reason: a.id);
        expect(a.minTemp, inInclusiveRange(16, 18), reason: a.id);
        expect(p(const AcState(on: true)), isNot(codes.signal(a.off).pattern), reason: '${a.id} runs and stops');
      }
    });

    test('modes a unit does not have are not offered', () {
      expect({for (final a in codes.ac.values) if (!a.modes.contains('H')) a.id}, {'SHARP_AC_2', 'DELONGHI_AC'});
      expect(codes.ac.values.every((a) => a.modes.contains('C')), isTrue);
      expect(codes.ac['COOLIX']!.minTemp, 17);
    });

    test('every brand and protocol the lists name exists', () {
      for (final e in acBrands.entries) {
        for (final p in e.value) {
          expect(codes.ac, contains(p), reason: e.key);
        }
      }
      for (final p in acCommon) {
        expect(codes.ac, contains(p));
      }
      for (final k in Kind.values) {
        final brands = brandsOf(codes, k);
        expect(brands.toSet().length, brands.length, reason: k.name);
        for (final b in [...brands, 'ماركة تانية']) {
          final c = candidatesFor(codes, k, b);
          expect(c, isNotEmpty, reason: b);
          expect(c.map((x) => x.id).toSet().length, c.length, reason: '$b has a code twice');
          for (final x in c) {
            k == Kind.ac ? acOf(codes, x.id) : buttonsOf(codes, x.id);
          }
        }
      }
    });
  });

  test('brand search takes Arabic and English', () {
    expect(brandMatches('Samsung', 'سامسونج'), isTrue);
    expect(brandMatches('Samsung', 'sam'), isTrue);
    expect(brandMatches('LG', 'ال جي'), isTrue);
    expect(brandMatches('Unionaire', 'يونيون اير'), isTrue);
    expect(brandMatches('Sony', 'توشيبا'), isFalse);
  });

  testWidgets('pairing a TV: no, no, yes, then the saved remote works', (t) async {
    final remotes = await start(t);
    await tapKey(t, 'kind-tv');
    await tapKey(t, 'brand-Samsung');
    expect(find.textContaining('مسجّل لماركة سامسونج'), findsOneWidget);
    await tapKey(t, 'try');
    expect(sent, hasLength(1));
    await tapKey(t, 'next');
    await tapKey(t, 'next');
    expect(sent, hasLength(3));
    expect(find.textContaining('كود 3 من'), findsOneWidget);
    await tapKey(t, 'works');
    expect(remotes.all.single.code, 'tv:Samsung:2');
    expect(find.byKey(const Key('key-vol+')), findsOneWidget);
    await tapKey(t, 'key-vol+');
    expect(sent, hasLength(4));
    expect(await SharedPreferences.getInstance().then((p) => p.getString('remotes')), contains('tv:Samsung:2'));
  });

  testWidgets('an air conditioner sends its whole state, and only while it is on', (t) async {
    final remotes = await start(t, saved: [saved(Kind.ac, 'Carrier', 'ac:COOLIX')]);
    await tapKey(t, 'remote-1');
    await tapKey(t, 'temp-');
    expect(sent, isEmpty);
    expect(remotes.all.single.ac.temp, 23);
    await tapKey(t, 'power');
    final a = codes.ac['COOLIX']!;
    expect(sent.last.$2, codes.signal(codes.acSignal(a, 'C230', starting: true)).pattern);
    await tapKey(t, 'mode');
    expect(sent.last.$2, codes.signal(codes.acSignal(a, 'H230', starting: false)).pattern);
    await tapKey(t, 'quick-cool');
    expect(sent.last.$2, codes.signal(codes.acSignal(a, 'C183', starting: false)).pattern);
    await tapKey(t, 'power');
    expect(sent.last.$2, codes.signal(a.off).pattern);
    expect(remotes.all.single.ac.on, isFalse);
  });

  testWidgets('a unit whose protocol flips the power is not switched off by a temperature key', (t) async {
    await start(t, saved: [saved(Kind.ac, 'Hisense', 'ac:KELON', ac: const AcState(on: true))]);
    await tapKey(t, 'remote-1');
    await tapKey(t, 'temp+');
    final a = codes.ac['KELON']!;
    expect(a.flips, isTrue);
    expect(sent.last.$2, codes.signal(codes.acSignal(a, 'C250', starting: false)).pattern);
    expect(sent.last.$2, isNot(codes.signal(codes.acSignal(a, 'C250', starting: true)).pattern));
  });

  testWidgets('automatic search moves on alone and stops', (t) async {
    await start(t);
    await tapKey(t, 'kind-ac');
    await tapKey(t, 'brand-Gree');
    await t.ensureVisible(find.byKey(const Key('auto')));
    await t.tap(find.byKey(const Key('auto')));
    await t.pump(const Duration(milliseconds: 2300));
    await t.pump(const Duration(milliseconds: 2300));
    expect(sent, hasLength(3));
    await t.tap(find.byKey(const Key('auto')));
    await t.pump(const Duration(seconds: 6));
    expect(sent, hasLength(3));
    expect(find.textContaining('كود 3 من'), findsOneWidget);
    await tapKey(t, 'prev');
    expect(find.textContaining('كود 2 من'), findsOneWidget);
  });

  testWidgets('a brand without a published code says so', (t) async {
    await start(t);
    await tapKey(t, 'kind-ac');
    await t.enterText(find.byKey(const Key('search')), 'يونيون');
    await t.pumpAndSettle();
    await tapKey(t, 'brand-Unionaire');
    expect(find.textContaining('ملهاش كود منشور'), findsOneWidget);
    expect(find.textContaining('كود عام'), findsOneWidget);
  });

  testWidgets('a phone without a transmitter is told', (t) async {
    Ir.available.value = false;
    await start(t);
    expect(find.byKey(const Key('no-ir')), findsOneWidget);
  });

  testWidgets('rename, another code, delete', (t) async {
    final remotes = await start(t, saved: [saved(Kind.tv, 'LG', 'tv:LG:0')]);
    await tapKey(t, 'remote-1');
    await tapKey(t, 'remote-menu');
    await t.tap(find.text('غيّر الاسم'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'تلفزيون الصالة');
    await t.tap(find.text('حفظ'));
    await t.pumpAndSettle();
    expect(remotes.all.single.name, 'تلفزيون الصالة');
    await tapKey(t, 'remote-menu');
    await t.tap(find.textContaining('جرّب كود تاني'));
    await t.pumpAndSettle();
    expect(find.textContaining('كود 2 من'), findsOneWidget);
    await tapKey(t, 'try');
    await tapKey(t, 'works');
    expect(remotes.all.single.code, 'tv:LG:1');
    expect(remotes.all.single.name, 'تلفزيون الصالة');
    await tapKey(t, 'remote-menu');
    await t.tap(find.text('امسح الريموت'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('delete-yes')));
    await t.pumpAndSettle();
    expect(remotes.all, isEmpty);
    expect(find.text('عاوز تتحكم في إيه؟'), findsOneWidget);
  });

  test('a saved remote whose code is gone is skipped, not a crash', () async {
    SharedPreferences.setMockInitialValues({
      'remotes': jsonEncode([saved(Kind.ac, 'X', 'ac:NOPE').toJson(), saved(Kind.tv, 'LG', 'tv:LG:0', id: '2').toJson()]),
    });
    expect(Remotes(await SharedPreferences.getInstance(), codes).all.single.id, '2');
  });

  for (final text in [1.0, 1.4]) {
    testWidgets('every screen fits a small phone, text x$text', (t) async {
      final all = [
        saved(Kind.ac, 'Mitsubishi Electric', 'ac:MITSUBISHI_AC', ac: const AcState(on: true, mode: AcMode.heat, temp: 28)),
        saved(Kind.tv, 'Samsung', 'tv:Samsung:0', id: '2'),
        saved(Kind.fan, 'Honeywell', 'fan:Honeywell:0', id: '3'),
        saved(Kind.box, 'Thomson', 'box:Thomson:0', id: '4'),
        saved(Kind.audio, 'Sony', 'audio:Sony:0', id: '5'),
        saved(Kind.projector, 'Epson', 'projector:Epson:0', id: '6'),
      ];
      await start(t, size: const Size(320, 568), text: text, saved: all);
      for (final r in all) {
        await tapKey(t, 'remote-${r.id}');
        if (find.byKey(const Key('numbers')).evaluate().isNotEmpty) await tapKey(t, 'numbers');
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await t.drag(find.byType(Scrollable).last, const Offset(0, 3000));
        await t.pumpAndSettle();
      }
      await tapKey(t, 'kind-box');
      await tapKey(t, 'brand-Astra');
      await tapKey(t, 'try');
    });
  }
}
