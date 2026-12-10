import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri_age/core/format.dart';
import 'package:hijri_age/engine/calendar.dart';
import 'package:hijri_age/l10n/strings.dart';
import 'package:hijri_age/main.dart';
import 'package:hijri_age/screens/convert_screen.dart';
import 'package:hijri_age/screens/settings_screen.dart';
import 'package:hijri_age/state/app_state.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
  }
  await cairo.load();
}

void main() {
  setUpAll(() async {
    for (final l in appLangs) {
      await initializeDateFormatting(l);
    }
    await loadFonts();
  });

  Future<AppState> start(WidgetTester tester, String lang, [Map<String, Object> extra = const {}]) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'lang': lang, 'theme': 1, ...extra});
    final app = AppState(await SharedPreferences.getInstance());
    await tester.pumpWidget(HijriRoot(app: app, checkUpdates: false));
    await tester.pump();
    return app;
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  testWidgets('convert both ways', (tester) async {
    await start(tester, 'en');
    final today = dateOnly(DateTime.now());
    expect(find.text(hijriText('en', toHijri(today))), findsWidgets);

    final convert = tester.state<ConvertScreenState>(find.byType(ConvertScreen));
    convert.setGregorian(DateTime(2025, 3, 1));
    await tester.pump();
    expect(find.text('1 Ramadan 1446 AH'), findsOneWidget);

    await tester.tap(find.text('Hijri → Gregorian'));
    await tester.pumpAndSettle();
    convert.setHijri(const HDate(1447, 1, 1));
    await tester.pump();
    expect(find.text('June 26, 2025'), findsOneWidget);

    // a 30th that does not exist
    final short = [for (var m = 1; m <= 12; m++) if (hijriMonthLength(1448, m) == 29) m].first;
    convert.setHijri(HDate(1448, short, 30));
    await tester.pump();
    expect(find.byKey(const Key('result-error')), findsOneWidget);
  });

  testWidgets('age from a Gregorian and a hijri birth date', (tester) async {
    final app = await start(tester, 'en', {'birth': '1990-05-15'});
    tester.state<HomeShellState>(find.byType(HomeShell)).go(1);
    await tester.pumpAndSettle();
    final today = dateOnly(DateTime.now());
    expect(find.text(spanText('en', gregorianSpan(DateTime(1990, 5, 15), today))), findsOneWidget);
    expect(find.byKey(const Key('age-hijri')), findsOneWidget);
    expect(find.byKey(const Key('next-g')), findsOneWidget);

    await tester.tap(find.text('Hijri'));
    await tester.pumpAndSettle();
    expect(app.birthHijri, isTrue);
    expect(find.byKey(const Key('birth-h')), findsOneWidget);

    // a future date is refused politely
    app.setBirth(today.add(const Duration(days: 3)), hijri: false);
    await tester.pump();
    expect(find.text('The date of birth is after today.'), findsOneWidget);
  });

  testWidgets('calendar moves between months and shows a day', (tester) async {
    await start(tester, 'en');
    tester.state<HomeShellState>(find.byType(HomeShell)).go(2);
    await tester.pumpAndSettle();
    final now = DateTime.now();
    expect(find.text(monthYear('en', DateTime(now.year, now.month))), findsOneWidget);
    await tester.tap(find.byKey(const Key('cal-next')));
    await tester.pumpAndSettle();
    expect(find.text(monthYear('en', DateTime(now.year, now.month + 1))), findsOneWidget);
    final d = DateTime(now.year, now.month + 1, 15);
    await tester.tap(find.byKey(Key('day-${d.year}-${d.month}-${d.day}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('day-hijri')), findsOneWidget);
    expect(find.text(hijriText('en', toHijri(d))), findsWidgets);
  });

  testWidgets('every language: all screens lay out without overflow', (tester) async {
    for (final lang in appLangs) {
      await start(tester, lang, {'birth': '1988-02-29'});
      expect(Directionality.of(tester.element(find.byType(HomeShell))), lang == 'ar' || lang == 'ur' ? TextDirection.rtl : TextDirection.ltr);
      tester.state<ConvertScreenState>(find.byType(ConvertScreen)).setHijri(const HDate(1447, 9, 1));
      await tester.tap(find.text(tx(lang, 'h2g')));
      await tester.pumpAndSettle();
      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      for (final i in [1, 2, 3, 0]) {
        shell.go(i);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const Key('settings-btn')));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      await back(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }
  });
}
