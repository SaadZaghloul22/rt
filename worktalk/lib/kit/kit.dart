// Shared app shell (copied into each app as lib/kit/kit.dart by tools/new_app.py).
//
// - KitApp: MaterialApp with the banner frame, update check and theme. Arabic only, or several
//   languages: then it follows the phone until the user picks one in the settings (Lang).
// - showKitSettings: rate, share, ad privacy, privacy policy, about.
// - RateCard: the one-time card driven by StorePrompts.
// - shareCard: turns a RepaintBoundary into a PNG and opens the share sheet.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ads/ads.dart';
import '../services/store_prompts.dart';

class AppInfo {
  final String name;

  /// Name and share line in the other languages, by language code.
  final Map<String, String> names;
  final Map<String, String> shareLines;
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
    this.names = const {},
    this.shareLines = const {},
  });

  String nameIn(String code) => names[code] ?? name;
  String shareLineIn(String code) => shareLines[code] ?? shareLine;

  String get storeUrl => 'https://play.google.com/store/apps/details?id=$package';
  String get privacyUrl => 'https://github.com/SaadZaghloul22/azkar/blob/main/docs/$privacyDoc';
}

/// The language in use, for apps that speak more than one.
class Lang {
  Lang._();

  static const names = {
    'ar': 'العربية', 'en': 'English', 'ur': 'اردو', 'hi': 'हिन्दी', 'bn': 'বাংলা', 'id': 'Bahasa Indonesia', //
    'fil': 'Filipino', 'de': 'Deutsch', 'fr': 'Français', 'es': 'Español', 'ja': '日本語',
  };

  static SharedPreferences? _prefs;

  /// What the user picked; null follows the phone.
  static final picked = ValueNotifier<String?>(null);

  static void init(SharedPreferences prefs) {
    _prefs = prefs;
    picked.value = prefs.getString('lang');
  }

  static void pick(String code) {
    picked.value = code;
    _prefs?.setString('lang', code);
  }

  /// The phone's first language that the app speaks, or the app's own first one.
  static String resolve(List<String> spoken, Iterable<Locale> wanted) {
    if (spoken.contains(picked.value)) return picked.value!;
    for (final l in wanted) {
      final code = const {'tl': 'fil', 'in': 'id'}[l.languageCode] ?? l.languageCode;
      if (spoken.contains(code)) return code;
    }
    return spoken.first;
  }

  static String of(BuildContext context) => Localizations.localeOf(context).languageCode;
}

/// The words of the shared parts.
class KitWords {
  final String rate, share, privacy, version, language, like, card, later, now, update, restart;
  const KitWords(this.rate, this.share, this.privacy, this.version, this.language, this.like, this.card, this.later, this.now, this.update, this.restart);

  static const _egyptian = KitWords('قيّم التطبيق', 'شارك التطبيق مع أصحابك', 'سياسة الخصوصية', 'الإصدار', 'اللغة', 'عجبك التطبيق؟',
      'تقييمك على Google Play يساعدنا نضيف محتوى أكتر.', 'مش دلوقتي', 'قيّم الآن', 'تم تنزيل تحديث جديد', 'إعادة التشغيل');
  static const _all = {
    'ar': KitWords('قيّم التطبيق', 'شارك التطبيق مع أصدقائك', 'سياسة الخصوصية', 'الإصدار', 'اللغة', 'هل أعجبك التطبيق؟', 'تقييمك على Google Play يساعدنا على إضافة المزيد.', 'لاحقًا', 'قيّم الآن', 'تم تنزيل تحديث جديد', 'إعادة التشغيل'),
    'en': KitWords('Rate the app', 'Share the app', 'Privacy policy', 'Version', 'Language', 'Enjoying the app?', 'Your rating on Google Play helps us add more.', 'Later', 'Rate now', 'An update is ready', 'Restart'),
    'ur': KitWords('ایپ کو ریٹ کریں', 'ایپ شیئر کریں', 'رازداری کی پالیسی', 'ورژن', 'زبان', 'ایپ پسند آئی؟', 'Google Play پر آپ کی ریٹنگ ہماری مدد کرتی ہے۔', 'بعد میں', 'ابھی ریٹ کریں', 'اپ ڈیٹ تیار ہے', 'دوبارہ شروع کریں'),
    'hi': KitWords('ऐप को रेट करें', 'ऐप शेयर करें', 'गोपनीयता नीति', 'वर्शन', 'भाषा', 'ऐप पसंद आया?', 'Google Play पर आपकी रेटिंग हमारी मदद करती है।', 'बाद में', 'अभी रेट करें', 'अपडेट तैयार है', 'फिर से शुरू करें'),
    'bn': KitWords('অ্যাপটি রেট করুন', 'অ্যাপটি শেয়ার করুন', 'গোপনীয়তা নীতি', 'ভার্সন', 'ভাষা', 'অ্যাপটি ভালো লেগেছে?', 'Google Play-তে আপনার রেটিং আমাদের সাহায্য করে।', 'পরে', 'এখনই রেট করুন', 'আপডেট প্রস্তুত', 'আবার চালু করুন'),
    'id': KitWords('Beri nilai aplikasi', 'Bagikan aplikasi', 'Kebijakan privasi', 'Versi', 'Bahasa', 'Suka aplikasinya?', 'Nilai Anda di Google Play membantu kami menambah isi.', 'Nanti', 'Beri nilai', 'Pembaruan siap', 'Mulai ulang'),
    'fil': KitWords('I-rate ang app', 'I-share ang app', 'Patakaran sa privacy', 'Bersyon', 'Wika', 'Nagustuhan mo ba ang app?', 'Nakakatulong sa amin ang rating mo sa Google Play.', 'Mamaya', 'I-rate ngayon', 'Handa na ang update', 'I-restart'),
    'de': KitWords('App bewerten', 'App teilen', 'Datenschutzerklärung', 'Version', 'Sprache', 'Gefällt dir die App?', 'Deine Bewertung bei Google Play hilft uns weiter.', 'Später', 'Jetzt bewerten', 'Ein Update ist bereit', 'Neu starten'),
    'fr': KitWords("Noter l'application", "Partager l'application", 'Politique de confidentialité', 'Version', 'Langue', "L'application vous plaît ?", 'Votre note sur Google Play nous aide beaucoup.', 'Plus tard', 'Noter', 'Une mise à jour est prête', 'Redémarrer'),
    'es': KitWords('Valorar la app', 'Compartir la app', 'Política de privacidad', 'Versión', 'Idioma', '¿Te gusta la app?', 'Tu valoración en Google Play nos ayuda mucho.', 'Más tarde', 'Valorar', 'Hay una actualización lista', 'Reiniciar'),
    'ja': KitWords('アプリを評価する', 'アプリを共有する', 'プライバシーポリシー', 'バージョン', '言語', 'アプリは気に入りましたか？', 'Google Play での評価が開発の励みになります。', 'あとで', '評価する', 'アップデートの準備ができました', '再起動'),
  };

  static KitWords of(BuildContext context) => forCode(Lang.of(context), Kit.of(context).languages.length);

  /// An app that only speaks Arabic speaks Egyptian.
  static KitWords forCode(String code, int languages) => languages == 1 && code == 'ar' ? _egyptian : _all[code] ?? _all['en']!;
}

/// Gives every route access to the app's details.
class Kit extends InheritedWidget {
  final AppInfo info;
  final List<String> languages;
  const Kit({super.key, required this.info, required this.languages, required super.child});

  static Kit of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Kit>()!;

  String get storeUrl => info.storeUrl;
  String get shareLine => info.shareLine;

  @override
  bool updateShouldNotify(Kit oldWidget) => oldWidget.info != info;
}

/// Phones bring their own fonts for these scripts; the names only matter for the store screenshots.
const _shotFonts = ['ShotDevanagari', 'ShotBengali', 'ShotJapanese', 'ShotEmoji'];

class KitApp extends StatefulWidget {
  final AppInfo info;
  final Widget home;
  final bool checkUpdates;

  /// Language codes the app speaks; the first one is used when the phone speaks none of them.
  final List<String> languages;
  const KitApp({super.key, required this.info, required this.home, this.checkUpdates = true, this.languages = const ['ar']});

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
      final spoken = widget.languages;
      final words = KitWords.forCode(Lang.resolve(spoken, WidgetsBinding.instance.platformDispatcher.locales), spoken.length);
      StorePrompts.checkUpdate(_messenger, readyText: words.update, restartText: words.restart);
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
      languages: widget.languages,
      child: ValueListenableBuilder<String?>(
        valueListenable: Lang.picked,
        builder: (context, picked, _) => MaterialApp(
        onGenerateTitle: (context) => info.nameIn(Lang.of(context)),
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _messenger,
        navigatorObservers: [Ads.observer],
        builder: (context, child) => AdsFrame(child: child!),
        locale: widget.languages.length == 1 ? Locale(widget.languages.first) : (widget.languages.contains(picked) ? Locale(picked!) : null),
        supportedLocales: [for (final l in widget.languages) Locale(l)],
        localeListResolutionCallback: (wanted, _) => Locale(Lang.resolve(widget.languages, wanted ?? const [])),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: 'Cairo',
          fontFamilyFallback: _shotFonts,
          colorScheme: scheme,
          appBarTheme: AppBarTheme(
            centerTitle: false,
            titleTextStyle: TextStyle(fontFamily: 'Cairo', fontFamilyFallback: _shotFonts, fontSize: 20, fontWeight: FontWeight.w800, color: scheme.onSurface),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              minimumSize: const Size(64, 52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              textStyle: const TextStyle(fontFamily: 'Cairo', fontFamilyFallback: _shotFonts, fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        home: widget.home,
        ),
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

/// Opens the share sheet with a picture that is already drawn.
Future<void> sharePng(Uint8List png, String text, {String file = 'picture.png'}) async {
  try {
    await SharePlus.instance.share(ShareParams(text: text, files: [XFile.fromData(png, mimeType: 'image/png')], fileNameOverrides: [file]));
  } catch (e) {
    debugPrint('share: $e');
  }
}

/// Asks for a rating once, after a couple of good moments. Takes no space otherwise.
class RateCard extends StatelessWidget {
  final String? title;
  const RateCard({super.key, this.title});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: StorePrompts.card,
        builder: (context, show, _) {
          if (!show) return const SizedBox.shrink();
          final scheme = Theme.of(context).colorScheme, words = KitWords.of(context);
          return Container(
            key: const Key('rate-card'),
            margin: const EdgeInsets.symmetric(vertical: 8),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title ?? words.like, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text(words.card, style: const TextStyle(fontSize: 13.5)),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: StorePrompts.closeCard, child: Text(words.later)),
                TextButton(
                  onPressed: () async {
                    await StorePrompts.closeCard();
                    await StorePrompts.openStore();
                  },
                  child: Text(words.now, style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ]),
            ]),
          );
        },
      );
}

/// The settings sheet every app shares; [extra] rows go first.
void showKitSettings(BuildContext context, {List<Widget> extra = const [], String? about}) {
  final kit = Kit.of(context), info = kit.info, words = KitWords.of(context), code = Lang.of(context);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ...extra,
          if (kit.languages.length > 1)
            ListTile(
              key: const Key('language'),
              leading: const Icon(Icons.translate_rounded),
              title: Text(words.language),
              subtitle: Text(Lang.names[code]!),
              onTap: () {
                Navigator.pop(context);
                pickLanguage(context);
              },
            ),
          ListTile(
            leading: const Icon(Icons.star_outline_rounded),
            title: Text(words.rate),
            onTap: () async {
              if (!await StorePrompts.openStore()) await openUrl(info.storeUrl);
            },
          ),
          ListTile(
            leading: const Icon(Icons.share_outlined),
            title: Text(words.share),
            onTap: () => SharePlus.instance.share(ShareParams(text: '${info.shareLineIn(code)}\n${info.storeUrl}')),
          ),
          const AdsPrivacyTile(),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(words.privacy),
            onTap: () => openUrl(info.privacyUrl),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: Text(info.nameIn(code)),
            subtitle: Text('${words.version} ${info.version}${about == null ? '' : '\n$about'}'),
          ),
        ]),
      ),
    ),
  );
}

/// A sheet with the app's languages, each in its own name.
void pickLanguage(BuildContext context) {
  final kit = Kit.of(context), code = Lang.of(context);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final l in kit.languages)
            ListTile(
              key: Key('lang-$l'),
              title: Text(Lang.names[l]!, style: TextStyle(fontSize: 17, fontWeight: l == code ? FontWeight.w800 : FontWeight.w600)),
              trailing: l == code ? const Icon(Icons.check_rounded) : null,
              onTap: () {
                Navigator.pop(sheet);
                Lang.pick(l);
              },
            ),
        ]),
      ),
    ),
  );
}
