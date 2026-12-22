// Shared app shell (copied into each app as lib/kit/kit.dart by tools/new_app.py).
//
// - KitApp: Arabic MaterialApp with the banner frame, update check and theme.
// - showKitSettings: rate, share, ad privacy, privacy policy, about.
// - RateCard: the one-time card driven by StorePrompts.
// - shareCard: turns a RepaintBoundary into a PNG and opens the share sheet.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ads/ads.dart';
import '../services/store_prompts.dart';

class AppInfo {
  final String name;
  final String version;
  final String package;
  final String privacyDoc;
  final String shareLine;
  final Color seed;
  final Color accent;
  final Brightness brightness;

  /// Page background when the one made from [seed] does not fit.
  final Color? surface;

  const AppInfo({
    required this.name,
    required this.version,
    required this.package,
    required this.privacyDoc,
    required this.shareLine,
    required this.seed,
    required this.accent,
    this.brightness = Brightness.light,
    this.surface,
  });

  String get storeUrl => 'https://play.google.com/store/apps/details?id=$package';
  String get privacyUrl => 'https://github.com/SaadZaghloul22/azkar/blob/main/docs/$privacyDoc';
}

/// Gives every route access to the app's details.
class Kit extends InheritedWidget {
  final AppInfo info;
  const Kit({super.key, required this.info, required super.child});

  static AppInfo of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Kit>()!.info;

  @override
  bool updateShouldNotify(Kit oldWidget) => oldWidget.info != info;
}

class KitApp extends StatefulWidget {
  final AppInfo info;
  final Widget home;
  final bool checkUpdates;
  const KitApp({super.key, required this.info, required this.home, this.checkUpdates = true});

  @override
  State<KitApp> createState() => _KitAppState();
}

class _KitAppState extends State<KitApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    if (!widget.checkUpdates) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      StorePrompts.checkUpdate(_messenger, readyText: 'تم تنزيل تحديث جديد', restartText: 'إعادة التشغيل');
    });
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final scheme = ColorScheme.fromSeed(
      seedColor: info.seed,
      primary: info.brightness == Brightness.light ? info.seed : info.accent,
      secondary: info.accent,
      brightness: info.brightness,
      surface: info.surface,
    );
    return Kit(
      info: info,
      child: MaterialApp(
        title: info.name,
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _messenger,
        navigatorObservers: [Ads.observer],
        builder: (context, child) => AdsFrame(child: child!),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: 'Cairo',
          colorScheme: scheme,
          appBarTheme: AppBarTheme(
            centerTitle: false,
            titleTextStyle: TextStyle(fontFamily: 'Cairo', fontSize: 20, fontWeight: FontWeight.w800, color: scheme.onSurface),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              minimumSize: const Size(64, 52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        home: widget.home,
      ),
    );
  }
}

Future<void> openUrl(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (e) {
    debugPrint('open: $e');
  }
}

/// Renders the widget under [key] to a PNG and opens the share sheet with [text].
/// Falls back to sharing the text alone when the picture could not be made.
Future<void> shareCard(GlobalKey key, String text, {String file = 'card.png', double pixelRatio = 3}) async {
  Uint8List? png;
  try {
    final box = key.currentContext?.findRenderObject();
    if (box is RenderRepaintBoundary) {
      final image = await box.toImage(pixelRatio: pixelRatio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      png = data?.buffer.asUint8List();
    }
  } catch (e) {
    debugPrint('card: $e');
  }
  try {
    await SharePlus.instance.share(
      png == null
          ? ShareParams(text: text)
          : ShareParams(text: text, files: [XFile.fromData(png, mimeType: 'image/png')], fileNameOverrides: [file]),
    );
  } catch (e) {
    debugPrint('share: $e');
  }
}

/// Asks for a rating once, after a couple of good moments. Takes no space otherwise.
class RateCard extends StatelessWidget {
  final String title;
  const RateCard({super.key, this.title = 'عجبك التطبيق؟'});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: StorePrompts.card,
        builder: (context, show, _) {
          if (!show) return const SizedBox.shrink();
          final scheme = Theme.of(context).colorScheme;
          return Container(
            key: const Key('rate-card'),
            margin: const EdgeInsets.symmetric(vertical: 8),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const Text('تقييمك على Google Play يساعدنا نضيف محتوى أكتر.', style: TextStyle(fontSize: 13.5)),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: StorePrompts.closeCard, child: const Text('مش دلوقتي')),
                TextButton(
                  onPressed: () async {
                    await StorePrompts.closeCard();
                    await StorePrompts.openStore();
                  },
                  child: const Text('قيّم الآن', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ]),
            ]),
          );
        },
      );
}

/// The settings sheet every app shares; [extra] rows go first.
void showKitSettings(BuildContext context, {List<Widget> extra = const [], String? about}) {
  final info = Kit.of(context);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ...extra,
          ListTile(
            leading: const Icon(Icons.star_outline_rounded),
            title: const Text('قيّم التطبيق'),
            onTap: () async {
              if (!await StorePrompts.openStore()) await openUrl(info.storeUrl);
            },
          ),
          ListTile(
            leading: const Icon(Icons.share_outlined),
            title: const Text('شارك التطبيق مع أصحابك'),
            onTap: () => SharePlus.instance.share(ShareParams(text: '${info.shareLine}\n${info.storeUrl}')),
          ),
          const AdsPrivacyTile(),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('سياسة الخصوصية'),
            onTap: () => openUrl(info.privacyUrl),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: Text(info.name),
            subtitle: Text('الإصدار ${info.version}${about == null ? '' : '\n$about'}'),
          ),
        ]),
      ),
    ),
  );
}
