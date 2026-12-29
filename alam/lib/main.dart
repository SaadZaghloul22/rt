import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'bridge.dart';
import 'services/flag_hour.dart';
import 'services/store_prompts.dart';

const sky = Color(0xFF4FB3D9);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await StorePrompts.init(await SharedPreferences.getInstance());
  runApp(const FlagApp());
}

class FlagApp extends StatefulWidget {
  const FlagApp({super.key});

  @override
  State<FlagApp> createState() => _FlagAppState();
}

class _FlagAppState extends State<FlagApp> with WidgetsBindingObserver {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  WebViewController? _web;
  StreamSubscription<Uri>? _links;
  bool _started = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _links?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _run('window.flagResume&&flagResume()');
    if (state == AppLifecycleState.paused) _run('window.flagPause&&flagPause()');
  }

  Future<void> _run(String js) async {
    if (!_ready) return;
    try {
      await _web?.runJavaScript(js);
    } catch (e) {
      debugPrint('page: $e');
    }
  }

  /// Loads the page once the size of the status and navigation bars is known.
  Future<void> _start(EdgeInsets pad) async {
    if (_started) return;
    _started = true;
    final links = AppLinks();
    String? team;
    try {
      team = teamOf(await links.getInitialLink());
    } catch (e) {
      debugPrint('link: $e');
    }
    final web = WebViewController();
    await web.setJavaScriptMode(JavaScriptMode.unrestricted);
    await web.setBackgroundColor(sky);
    await web.setVerticalScrollBarEnabled(false);
    await web.addJavaScriptChannel('FlagApp', onMessageReceived: (m) => _asked(m.message));
    await web.setNavigationDelegate(NavigationDelegate(
      onPageFinished: (_) {
        _ready = true;
        if (mounted) setState(() {});
      },
      // The game is one page: nothing in it may open another site inside the app.
      onNavigationRequest: (r) => r.url.startsWith(site) || r.url.startsWith('data:') || r.url == 'about:blank' ? NavigationDecision.navigate : NavigationDecision.prevent,
    ));
    final platform = web.platform;
    if (platform is AndroidWebViewController) {
      await platform.setMediaPlaybackRequiresUserGesture(false);
      await platform.setTextZoom(100);
    }
    final html = await rootBundle.loadString('assets/game.html');
    await web.loadHtmlString(withInsets(html, pad.top, pad.bottom), baseUrl: baseUrl(team));
    _links = links.uriLinkStream.listen((u) {
      final t = teamOf(u);
      if (t != null) _run("window.flagTeam&&flagTeam('$t')");
    }, onError: (Object e) => debugPrint('link: $e'));
    if (mounted) setState(() => _web = web);
    unawaited(StorePrompts.checkUpdate(_messenger, readyText: 'التحديث جاهز', restartText: 'تشغيل'));
  }

  Future<void> _asked(String raw) async {
    final r = PageRequest.parse(raw);
    if (r == null) return;
    if (r.win) await StorePrompts.success();
    final remind = r.remind;
    if (remind != null) await _remind(remind);
    final text = r.share;
    if (text == null) return;
    try {
      await SharePlus.instance.share(ShareParams(
        text: text,
        files: r.file == null ? null : [XFile.fromData(r.file!, mimeType: r.mime)],
        fileNameOverrides: r.file == null ? null : [r.name],
      ));
    } catch (e) {
      debugPrint('share: $e');
    }
  }

  Future<void> _remind(Remind r) async {
    try {
      if (!r.on) {
        await FlagHour.off();
        return;
      }
      final ok = await FlagHour.on(hour: r.hour, minute: r.minute, title: r.title, body: r.body, ask: r.ask);
      await _run('window.flagRemind&&flagRemind($ok)');
    } catch (e) {
      debugPrint('remind: $e');
      if (r.ask) await _run('window.flagRemind&&flagRemind(false)');
    }
  }

  Future<void> _back() async {
    try {
      if (_ready) {
        final r = await _web?.runJavaScriptReturningResult('window.flagBack?flagBack():false');
        if (r == true || r == 'true') return;
      }
    } catch (e) {
      debugPrint('back: $e');
    }
    await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _messenger,
        title: "Don't Drop It",
        theme: ThemeData(colorSchemeSeed: sky),
        home: PopScope(
          canPop: false,
          onPopInvokedWithResult: (done, _) {
            if (!done) _back();
          },
          child: Builder(builder: (context) {
            final pad = MediaQuery.viewPaddingOf(context);
            if (!_started) WidgetsBinding.instance.addPostFrameCallback((_) => _start(pad));
            final web = _web;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent),
              child: Scaffold(
                backgroundColor: sky,
                resizeToAvoidBottomInset: false,
                body: web == null
                    ? const SizedBox.expand()
                    : WebViewWidget(
                        controller: web,
                        // The finger stays on the rope for minutes: the page gets every touch at once.
                        gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)},
                      ),
              ),
            );
          }),
        ),
      );
}
