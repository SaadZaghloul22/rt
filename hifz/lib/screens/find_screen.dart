import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../ear/finder.dart';
import '../ear/hearing.dart';
import '../ear/match.dart' show openingLength;
import '../l10n/strings.dart';
import '../quran/quran.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'reader_screen.dart';
import 'start.dart';

/// He recites any verse, and the app shows where it is.
class FindScreen extends StatefulWidget {
  const FindScreen({super.key});
  @override
  State<FindScreen> createState() => _FindScreenState();
}

class _FindScreenState extends State<FindScreen> with WidgetsBindingObserver {
  late final AppState app = context.read<AppState>();
  Hearing? _in;
  Finder? _finder;
  String? _error;
  bool _open = false;
  List<String> _heard = const [];
  List<Place> _maybe = const [];
  Place? _found;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _begin();
  }

  Future<void> _begin() async {
    _in?.dispose();
    final h = _in = Hearing(app.ear, app.vocab, onWords: _words, onFail: (why) => _stop(error: why), onTick: (s) {
      if (s >= 120) _stop();
    });
    setState(() {
      _error = null;
      _open = false;
      _heard = const [];
      _maybe = const [];
      _found = null;
    });
    final f = await app.finder;
    if (!mounted || _in != h) return;
    _finder = f;
    await h.start();
    if (mounted && _in == h && _error == null) setState(() => _open = true);
  }

  void _stop({String? error}) {
    _in?.stop();
    if (mounted) {
      setState(() {
        _open = false;
        _error = error;
      });
    }
  }

  Future<void> _words(bool whole) async {
    final h = _in!, all = [for (final w in h.said) w.text];
    if (all.length > h.kept.length && h.silence < .4) all.removeLast(); // the newest word may be only half said
    var words = all.sublist(openingLength(all, basmala: false));
    if (words.length > 14) words = words.sublist(words.length - 14);
    final found = words.length < 3 ? const <Place>[] : _finder!.find(words);
    final sure = words.length >= 4 && Finder.sure(found, words.length);
    if (!mounted) return;
    setState(() {
      _heard = words;
      _maybe = [for (final p in found.take(3)) if (p.fit >= 2.5 && p.fit >= .6 * words.length && p.fit >= found.first.fit - 2) p];
      if (sure) _found = found.first;
    });
    if (sure) {
      app.ear.alert(sound: false).catchError((_) {});
      _stop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _open) _stop(); // Android silences the microphone in the background
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _in?.dispose();
    super.dispose();
  }

  void _show(Place p) {
    _stop();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReaderScreen(sura: app.quran.sura(p.s), ayah: p.ayah)));
  }

  /// The verse from the words he said.
  String _part(Place p) => '${p.index > 0 ? '… ' : ''}${[for (final w in app.quran.sura(p.s).words(p.ayah).skip(p.index)) w.shown].join(' ')}';
  String _verse(Place p) => [for (final w in app.quran.sura(p.s).words(p.ayah)) w.shown].join(' ');

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context), s = t.colorScheme, size = context.select<AppState, double>((a) => a.size), found = _found;
    TextStyle quran(double by, Color c) => TextStyle(fontFamily: quranFont, fontSize: size * by, height: 2, color: c);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('go_find'))),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              Measure(
                child: found != null
                    ? Container(
                        key: const Key('found'),
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                        decoration: BoxDecoration(color: s.primaryContainer, borderRadius: BorderRadius.circular(22)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(context.t('f_found'), style: t.textTheme.bodyMedium?.copyWith(color: s.onPrimaryContainer)),
                          const SizedBox(height: 4),
                          Text(app.rangeText(Range(found.s, found.ayah, found.ayah)), key: const Key('found-name'), style: t.textTheme.headlineSmall?.copyWith(color: s.onPrimaryContainer)),
                          const SizedBox(height: 10),
                          SizedBox(width: double.infinity, child: Text(_verse(found), textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: quran(.9, s.onPrimaryContainer))),
                        ]),
                      )
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                          context.t(_error != null
                              ? 'fail_$_error'
                              : _open && _heard.length >= 9
                                  ? 'f_more'
                                  : _open || _heard.isNotEmpty
                                      ? 'f_body'
                                      : 'opening'),
                          style: t.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 14),
                        if (_in != null) ValueListenableBuilder(valueListenable: _in!.level, builder: (_, v, _) => Fill(v, height: 10)),
                        const SizedBox(height: 22),
                        // plain spelling, as heard: this is not the text of the mushaf
                        SizedBox(width: double.infinity, child: Text(_heard.join(' '), key: const Key('heard'), textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: t.textTheme.titleLarge?.copyWith(color: s.onSurfaceVariant, height: 1.8))),
                        if (_maybe.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          Text(context.t('f_maybe'), style: t.textTheme.bodySmall),
                          const SizedBox(height: 6),
                          for (final p in _maybe)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Card(
                                clipBehavior: Clip.antiAlias,
                                child: ListTile(
                                  title: Text(app.rangeText(Range(p.s, p.ayah, p.ayah)), style: t.textTheme.titleMedium),
                                  subtitle: Text(_part(p), textDirection: TextDirection.rtl, maxLines: 1, overflow: TextOverflow.ellipsis, style: quran(.66, s.onSurfaceVariant)),
                                  onTap: () => _show(p),
                                ),
                              ),
                            ),
                        ],
                      ]),
              ),
            ]),
          ),
          if (found != null)
            Foot(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Expanded(child: OutlinedButton(key: const Key('find-open'), onPressed: () => _show(found), child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t('f_open'))))),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton(key: const Key('find-again'), onPressed: _begin, child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t('f_again'))))),
                ]),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('find-recite'),
                    icon: const Icon(Icons.mic_none_rounded),
                    label: Text(context.t('f_recite')),
                    onPressed: () => startRecital(context, app.stretch(found.s, found.ayah)),
                  ),
                ),
              ]),
            )
          else if (!_open && (_error != null || _heard.isNotEmpty || (_in?.seconds.value ?? 0) > 0))
            Foot(child: SizedBox(width: double.infinity, child: FilledButton(key: const Key('find-retry'), onPressed: _begin, child: Text(context.t('retry'))))),
        ]),
      ),
    );
  }
}
