import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'bridge.dart';
import 'page_server.dart';
import 'services/store_prompts.dart';

const sun = Color(0xFFFFCB2E);

/// Test builds only: plays a round by itself with two drawn faces instead of the camera.
const demo = bool.fromEnvironment('DEMO');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await StorePrompts.init(await SharedPreferences.getInstance());
  runApp(const StoneApp());
}

class StoneApp extends StatefulWidget {
  const StoneApp({super.key});

  @override
  State<StoneApp> createState() => _StoneAppState();
}

class _StoneAppState extends State<StoneApp> with WidgetsBindingObserver {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  WebViewController? _web;
  PageServer? _server;
  EdgeInsets _pad = EdgeInsets.zero;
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
    _server?.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _run('window.stoneResume&&stoneResume()');
    if (state == AppLifecycleState.paused) _run('window.stonePause&&stonePause()');
  }

  Future<void> _run(String js) async {
    if (!_ready) return;
    try {
      await _web?.runJavaScript(js);
    } catch (e) {
      debugPrint('page: $e');
    }
  }

  Future<void> _start() async {
    if (_started) return;
    _started = true;
    final server = _server = await PageServer.start();
    final web = WebViewController(
      onPermissionRequest: (r) => r.types.length == 1 && r.types.contains(WebViewPermissionResourceType.camera) ? r.grant() : r.deny(),
    );
    await web.setJavaScriptMode(JavaScriptMode.unrestricted);
    await web.setBackgroundColor(sun);
    await web.setVerticalScrollBarEnabled(false);
    await web.addJavaScriptChannel('StoneApp', onMessageReceived: (m) => _asked(m.message));
    if (demo) await web.setOnConsoleMessage((m) => debugPrint('PAGE ${m.level.name} ${m.message}'));
    await web.setNavigationDelegate(NavigationDelegate(
      onPageFinished: (_) {
        _ready = true;
        _run(insetsScript(_pad.top, _pad.bottom));
      },
      // The game is one page: nothing in it may open another site inside the app.
      onNavigationRequest: (r) => r.url.startsWith('${server.origin}/') ? NavigationDecision.navigate : NavigationDecision.prevent,
    ));
    final platform = web.platform;
    if (platform is AndroidWebViewController) {
      await platform.setMediaPlaybackRequiresUserGesture(false);
      await platform.setTextZoom(100);
    }
    await web.loadRequest(Uri.parse('${server.origin}/index.html${demo ? '?demo=auto' : ''}'));
    if (mounted) setState(() => _web = web);
    unawaited(StorePrompts.checkUpdate(_messenger, readyText: 'التحديث جاهز · Update ready', restartText: 'OK'));
  }

  Future<void> _asked(String raw) async {
    final r = PageRequest.parse(raw);
    if (r == null) return;
    if (r.camera) {
      var ok = false;
      try {
        ok = (await Permission.camera.request()).isGranted;
      } catch (e) {
        debugPrint('camera: $e');
      }
      await _run('window.stoneCamera&&stoneCamera($ok)');
    }
    if (r.settings) await openAppSettings();
    if (r.win) await StorePrompts.success();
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

  Future<void> _back() async {
    try {
      if (_ready) {
        final r = await _web?.runJavaScriptReturningResult('window.stoneBack?stoneBack():false');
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
        title: 'Stone Face',
        theme: ThemeData(colorSchemeSeed: sun),
        home: PopScope(
          canPop: false,
          onPopInvokedWithResult: (done, _) {
            if (!done) _back();
          },
          child: Builder(builder: (context) {
            _pad = MediaQuery.viewPaddingOf(context);
            if (!_started) WidgetsBinding.instance.addPostFrameCallback((_) => _start());
            final web = _web;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent),
              child: Scaffold(
                backgroundColor: sun,
                resizeToAvoidBottomInset: false,
                body: web == null
                    ? const SizedBox.expand()
                    : WebViewWidget(controller: web, gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)}),
              ),
            );
          }),
        ),
      );
}
