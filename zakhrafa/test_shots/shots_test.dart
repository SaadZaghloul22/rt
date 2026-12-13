// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zakhrafa/core/theme.dart';
import 'package:zakhrafa/main.dart';
import 'package:zakhrafa/state/app_state.dart';

/// Loads Cairo plus every Noto font on the CI machine as fallbacks, so the
/// symbols render like on a phone.
Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
  }
  await cairo.load();
  await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  final dir = Directory('/usr/share/fonts/truetype/noto');
  final families = <String>[];
  if (dir.existsSync()) {
    final wanted = ['NotoSansJavanese', 'NotoSansSymbols2', 'NotoSansSymbols', 'NotoSansMath', 'NotoSans-',
      'NotoSansEgyptianHieroglyphs', 'NotoSansArabic', 'NotoSansCherokee', 'NotoSansMyanmar', 'NotoSansThai', 'NotoColorEmoji'];
    final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.ttf')).toList();
    for (final w in wanted) {
      final f = files.where((x) => x.path.split('/').last.startsWith(w) && (x.path.contains('Regular') || x.path.contains('Emoji'))).toList();
      if (f.isEmpty) continue;
      final name = 'Fb${families.length}';
      await (FontLoader(name)..addFont(Future.value(ByteData.sublistView(f.first.readAsBytesSync())))).load();
      families.add(name);
    }
  }
  for (final p in ['/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc', '/usr/share/fonts/opentype/noto/NotoSansCJKsc-Regular.otf']) {
    final f = File(p);
    if (!f.existsSync()) continue;
    final name = 'Fb${families.length}';
    await (FontLoader(name)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
    families.add(name);
    break;
  }
  debugPrint('fallback fonts: ${families.length}');
  AppTheme.fallback = families;
}

void main() {
  const size = Size(412, 915);
  const ratio = 2.625;
  final shotKey = GlobalKey();

  Future<void> settle(WidgetTester t, [int ms = 800]) async {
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
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await loadFonts();
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    for (final lang in ['ar', 'en']) {
      SharedPreferences.setMockInitialValues({'lang': lang, 'theme': 1});
      final app = AppState(await SharedPreferences.getInstance());
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: ZkRoot(app: app, checkUpdates: false)));
      await settle(tester);
      final p = lang == 'ar' ? '' : 'en_';
      final name = lang == 'ar' ? 'سلطان' : 'Sara';
      await tester.enterText(find.byKey(const Key('input')), name);
      await settle(tester, 600);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await shot(tester, '${p}01_styles');
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
      await settle(tester);
      await shot(tester, '${p}02_more');
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -9000));
      await settle(tester);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 500));
      await settle(tester);
      await shot(tester, '${p}07_art');
      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      shell.go(1);
      await settle(tester);
      await tester.enterText(find.byKey(const Key('game-input')), lang == 'ar' ? 'سلطان' : 'Sniper');
      await tester.enterText(find.byKey(const Key('tag-input')), 'KSA');
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await shot(tester, '${p}06_games');
      shell.go(2);
      await settle(tester);
      await shot(tester, '${p}03_symbols');
      if (lang == 'ar') {
        app.toggleFavorite('꧁ سـلـطـان ꧂');
        app.toggleFavorite('★彡 لـمـى 彡★');
        app.toggleFavorite('𝑺𝒂𝒓𝒂');
      } else {
        app.toggleFavorite('꧁ 𝓢𝓪𝓻𝓪 ꧂');
        app.toggleFavorite('░▒▓█ 𝗦𝗵𝗮𝗱𝗼𝘄 █▓▒░');
        app.toggleFavorite('xXNeonWolfXx');
        app.toggleFavorite('卂乚乇乂');
      }
      shell.go(3);
      await settle(tester);
      await shot(tester, '${p}04_saved');
      app.setTheme(2);
      shell.go(0);
      await settle(tester);
      await shot(tester, '${p}05_dark');
      app.setTheme(1);
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }
  });
}
