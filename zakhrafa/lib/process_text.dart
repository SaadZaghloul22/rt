import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/styles.dart';
import 'core/theme.dart';
import 'l10n/strings.dart';

/// Talks to ProcessTextActivity: `getText` returns the selected text, `finish`
/// returns the styled text to the app the user came from (or nothing on null).
const processTextChannel = MethodChannel('zakhrafa/process_text');

/// The sheet shown when the user picks "Fancy text" from the text-selection
/// menu of another app. No ads, no navigation: pick a style and go back.
class ProcessTextApp extends StatelessWidget {
  final String text;
  final bool readOnly;
  final String lang;
  final int themeMode;
  const ProcessTextApp({super.key, required this.text, required this.readOnly, required this.lang, this.themeMode = 0});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][themeMode.clamp(0, 2)],
        locale: Locale(lang),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: ProcessTextSheet(text: text, readOnly: readOnly, lang: lang),
      );
}

class ProcessTextSheet extends StatefulWidget {
  final String text;
  final bool readOnly;
  final String lang;
  const ProcessTextSheet({super.key, required this.text, required this.readOnly, required this.lang});

  @override
  State<ProcessTextSheet> createState() => _ProcessTextSheetState();
}

class _ProcessTextSheetState extends State<ProcessTextSheet> {
  late final TextEditingController ctl = TextEditingController(text: widget.text);
  late List<String> results = Zk.generate(widget.text);
  bool _done = false;

  String t(String key) => tx(widget.lang, key);

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  Future<void> _finish(String? value) async {
    if (_done) return;
    _done = true;
    try {
      await processTextChannel.invokeMethod('finish', {'text': value});
    } on MissingPluginException {
      // Running outside ProcessTextActivity (tests): nothing to return to.
    } on PlatformException {
      // The host activity is already gone.
    }
  }

  Future<void> _copy(String s, {bool thenClose = false}) async {
    await Clipboard.setData(ClipboardData(text: s));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t('copied')), duration: const Duration(milliseconds: 1200)));
    if (thenClose) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      await _finish(null);
    }
  }

  void _pick(String s) => widget.readOnly ? _copy(s, thenClose: true) : _finish(s);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final h = MediaQuery.sizeOf(context).height;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish(null);
      },
      child: Scaffold(
        backgroundColor: Colors.black54,
        body: Stack(children: [
          Positioned.fill(child: GestureDetector(key: const Key('pt-scrim'), onTap: () => _finish(null))),
          Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              color: scheme.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: h * .82, minHeight: h * .5),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        margin: const EdgeInsets.only(top: 10),
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(color: scheme.outlineVariant, borderRadius: BorderRadius.circular(2)),
                      ),
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 8, 0),
                        child: Row(children: [
                          const Icon(Icons.auto_awesome, color: AppColors.gold),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(t('pt_title'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                          ),
                          IconButton(
                            key: const Key('pt-close'),
                            tooltip: t('close'),
                            icon: const Icon(Icons.close),
                            onPressed: () => _finish(null),
                          ),
                        ]),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                        child: Text(widget.readOnly ? t('pt_readonly') : t('pt_hint'),
                            style: TextStyle(color: scheme.onSurface.withValues(alpha: .65), height: 1.5)),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: TextField(
                          key: const Key('pt-input'),
                          controller: ctl,
                          maxLength: 120,
                          onChanged: (v) => setState(() => results = Zk.generate(v)),
                          decoration: InputDecoration(
                            counterText: '',
                            isDense: true,
                            prefixIcon: const Icon(Icons.edit_rounded),
                            hintText: t('input_hint'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Flexible(
                        child: results.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(t('empty_input'), textAlign: TextAlign.center),
                              )
                            : ListView.separated(
                                key: const Key('pt-list'),
                                shrinkWrap: true,
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                                itemCount: results.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final s = results[i];
                                  return Card(
                                    margin: EdgeInsets.zero,
                                    child: InkWell(
                                      key: Key('pt-item-$i'),
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: () => _pick(s),
                                      child: Padding(
                                        padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 4, 10),
                                        child: Row(children: [
                                          Expanded(
                                            child: Text(s, style: const TextStyle(fontSize: 19, height: 1.5)),
                                          ),
                                          IconButton(
                                            key: Key('pt-copy-$i'),
                                            tooltip: t('copy'),
                                            icon: const Icon(Icons.copy_rounded, size: 20),
                                            onPressed: () => _copy(s),
                                          ),
                                        ]),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
