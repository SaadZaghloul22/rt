import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../ear/match.dart';
import '../l10n/strings.dart';
import '../quran/quran.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../state/recital.dart';
import '../widgets/common.dart';
import '../widgets/passage_view.dart';

/// Listening, then the marks.
class RecitalScreen extends StatefulWidget {
  const RecitalScreen({super.key, required this.range});
  final Range range;
  @override
  State<RecitalScreen> createState() => _RecitalScreenState();
}

class _RecitalScreenState extends State<RecitalScreen> with WidgetsBindingObserver {
  late final AppState app = context.read<AppState>();
  late RangeText text;
  late List<GlobalKey> _keys;
  late List<(int, int)> _parts;
  int _first = 0; // the part that stands at the top of the list; those before it lie above
  final _scroll = ScrollController();
  late Recital r;
  String? _note; // how the sura before this one went
  bool _fresh = false; // the note has just come
  Timer? _noted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _begin(widget.range);
  }

  void _begin(Range range) {
    app.remember(range);
    text = RangeText(app.quran, range);
    _keys = List.generate(text.length, (_) => GlobalKey());
    _parts = partsOf(text);
    _first = 0;
    _was = null;
    r = Recital(ear: app.ear, vocab: app.vocab, text: text, open: !app.hide, onSlip: app.slipped)
      ..addListener(_changed)
      ..reached.addListener(_followReader);
    unawaited(r.start());
  }

  void _turn(Range to) {
    _drop();
    _open(to);
  }

  void _open(Range to) {
    _noted?.cancel();
    _note = null;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _begin(to));
  }

  /// To another sura without going back to the list, at once. What he has recited is marked and saved behind it.
  void _move(Range to) {
    if (r.phase != Phase.checking && (r.phase != Phase.listening || r.reached.value < 0)) return _turn(to);
    _unhear();
    r.finish();
    _mark(r, text);
    _open(to);
  }

  /// Waits for the marks of a sura he has left. They are saved even when he closes this screen meanwhile.
  void _mark(Recital old, RangeText was) {
    final app = this.app;
    void look() {
      if (old.phase != Phase.done && old.phase != Phase.failed) return;
      old.removeListener(look);
      scheduleMicrotask(old.dispose); // not while it is still telling its listeners
      if (old.phase != Phase.done || !_save(app, old, was) || !mounted) return;
      final m = old.judged!.state, g = m.where((x) => x.good).length, off = m.where((x) => x.off).length;
      setState(() {
        _note = tx(app.lang, off > 0 ? 'moved_off' : 'moved', {'r': app.rangeText(was.range), 'g': g, 'n': g + off});
        _fresh = true;
      });
      _noted?.cancel();
      _noted = Timer(const Duration(seconds: 8), () {
        if (mounted) setState(() => _fresh = false);
      });
    }

    old.addListener(look);
  }

  /// False when nothing was recited.
  static bool _save(AppState app, Recital r, RangeText text) {
    final state = r.judged!.state;
    if (!state.any((m) => m != Mark.none)) return false;
    app.record(text, state, {...r.helped, ...r.mended}, seen: r.seen);
    app.timed(r.delay);
    if (app.reminderOn) armReminder(app).catchError((_) {});
    return true;
  }

  /// Saves what is known so far, in case he does not come back. The marks at the end take its place.
  void _keep() {
    final now = [for (final m in r.live) m.value];
    if (now.any((m) => m != Mark.none)) app.record(text, now, {...r.helped, ...r.told}, seen: {...r.seen});
  }

  Phase? _was;
  void _changed() {
    if (!mounted) return;
    if (r.phase == Phase.done && _was != Phase.done && _save(app, r, text) && r.judged!.state.every((m) => m.good) && r.mended.isEmpty) StorePrompts.success();
    _was = r.phase;
    setState(() {});
  }

  /// Keeps the word being said in the upper part of the screen.
  void _followReader() {
    final i = r.reached.value;
    if (i < 0 || !mounted) return;
    if (_keys[i].currentContext == null) {
      final part = _parts.indexWhere((p) => i < p.$2);
      if (part < 0 || !_scroll.hasClients) return;
      _scroll.jumpTo(0); // he has looked far away in the sura: back to where he recites
      if (part != _first) setState(() => _first = part);
      return;
    }
    final box = _keys[i].currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final y = box.localToGlobal(Offset.zero).dy, h = MediaQuery.sizeOf(context).height;
    if (y > h * .58 || y < 80) {
      Scrollable.ensureVisible(_keys[i].currentContext!, alignment: .3, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused || r.phase != Phase.listening) return;
    r.pause(); // Android silences the microphone in the background
    _keep();
  }

  void _unhear() {
    r.removeListener(_changed);
    r.reached.removeListener(_followReader);
  }

  void _drop() {
    _unhear();
    r.dispose();
  }

  void _again() => _turn(text.range);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _noted?.cancel();
    _drop();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    final nav = Navigator.of(context), lang = app.lang;
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tx(lang, 'leave_title')),
        content: Text(tx(lang, 'leave_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tx(lang, 'leave'))),
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tx(lang, 'stay'))),
        ],
      ),
    );
    if (go != true || !mounted) return;
    app.forget(text);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final running = r.phase == Phase.listening || r.phase == Phase.checking;
    return PopScope(
      canPop: !running,
      onPopInvokedWithResult: (did, _) {
        if (!did) _leave();
      },
      child: switch (r.phase) {
        Phase.done => _Result(recital: r, text: text, onAgain: _again, next: app.onward(text, r.judged!.state), onNext: _turn),
        Phase.failed => _Failed(why: r.error!, onAgain: _again),
        _ => _listening(context),
      },
    );
  }

  /// The name of the sura between two arrows that lead to its neighbours.
  Widget _pager() {
    Widget arrow(int by, IconData icon, String key) =>
        IconButton(key: Key(key), tooltip: context.t(key, {'s': app.suraName(AppState.step(text.range.s, by))}), icon: Icon(icon), onPressed: () => _move(app.hop(text.range, by)));

    return Container(
      height: 48,
      margin: const EdgeInsetsDirectional.only(start: 4, end: 12),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(24)),
      child: Row(children: [
      arrow(-1, Icons.chevron_left_rounded, 'prev_sura'),
      Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Text(app.rangeText(text.range), key: const Key('passage-name')))),
      arrow(1, Icons.chevron_right_rounded, 'next_sura'),
    ]));
  }

  Widget _listening(BuildContext context) {
    final t = Theme.of(context), on = r.phase == Phase.listening;
    final size = context.select<AppState, double>((a) => a.size);
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: _pager()),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 8, end: 20),
            child: ValueListenableBuilder(
              valueListenable: r.open,
              builder: (context, open, _) => Row(children: [
                IconButton(
                  key: const Key('look'),
                  tooltip: context.t(open ? 'hide_all' : 'show_all'),
                  isSelected: open,
                  icon: const Icon(Icons.visibility_outlined),
                  selectedIcon: const Icon(Icons.visibility_off_outlined),
                  onPressed: on || r.phase == Phase.opening ? r.look : null,
                ),
                IconButton(key: const Key('hint'), tooltip: context.t('hint'), icon: const Icon(Icons.lightbulb_outline_rounded), onPressed: on && !open ? r.hint : null),
                const AlertButton(),
                const Spacer(),
                SizedBox(width: 40, child: ValueListenableBuilder(valueListenable: r.level, builder: (_, v, _) => Fill(v, height: 8))),
                const SizedBox(width: 12),
                ValueListenableBuilder(
                  valueListenable: r.seconds,
                  builder: (_, s, _) => Text('${s ~/ 60}:${'${s % 60}'.padLeft(2, '0')}', style: t.textTheme.titleMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: ValueListenableBuilder(
                valueListenable: r.reached,
                builder: (context, at, _) => Text(
                  _note != null && _fresh && at >= 0
                      ? _note! // he has begun already
                      : (_note != null && at < 0 ? '$_note\n' : '') +
                          context.t(r.phase == Phase.opening
                              ? 'opening'
                              : !on
                                  ? 'checking'
                                  : r.resting
                                      ? 'paused'
                                      : r.tooQuiet
                                          ? 'quiet'
                                          : at >= text.length - 1
                                              ? 'at_end'
                                              : at < 0
                                                  ? 'go_on'
                                                  : 'hearing'),
                  key: const Key('line'),
                  style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              // turning the page with a swipe, only before he has begun
              onHorizontalDragEnd: (d) {
                final v = (d.primaryVelocity ?? 0) * (Directionality.of(context) == TextDirection.rtl ? 1 : -1);
                if (v.abs() > 500 && r.reached.value < 0) _move(app.hop(text.range, v > 0 ? 1 : -1));
              },
              child: ListenableBuilder(listenable: Listenable.merge([r.open, r.helpedCount]), builder: (_, _) => _verses(size)),
            ),
          ),
          Foot(
            child: Row(children: [
              // while it rests, going on is the thing to do
              Expanded(
                child: r.resting && on
                    ? FilledButton.icon(key: const Key('resume'), icon: const Icon(Icons.mic_none_rounded, size: 20), label: _fitted('resume'), onPressed: r.resume)
                    : OutlinedButton.icon(key: const Key('pause'), icon: const Icon(Icons.pause_rounded, size: 20), label: _fitted('pause'), onPressed: on ? r.pause : null),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: r.resting && on
                    ? OutlinedButton(key: const Key('finish'), onPressed: r.finish, child: _fitted('finish'))
                    : FilledButton(
                        key: const Key('finish'),
                        onPressed: on ? r.finish : null,
                        child: r.phase == Phase.checking ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.6, color: t.colorScheme.primary)) : _fitted('finish'),
                      ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _fitted(String key) => FittedBox(fit: BoxFit.scaleDown, child: Text(context.t(key)));

  /// The passage he recites. When he asks to see the sura, the rest of it stands before and after, and the passage stays where it was.
  Widget _verses(double size) {
    final open = r.open.value, range = text.range, sura = text.sura;
    Widget rest(int count, int Function(int i) ayah) => SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(itemCount: count, itemBuilder: (_, i) => Measure(child: RestVerse(sura: sura, ayah: ayah(i), size: size))),
        );
    Widget part(int i) {
      final (from, to) = _parts[i];
      return Measure(child: PassageView(key: ValueKey(from), text: text, marks: r.live, size: size, hidden: !open, pale: open, helped: r.helped, keys: _keys, from: from, to: to));
    }

    return CustomScrollView(
      controller: _scroll,
      center: _here,
      slivers: [
        if (open && range.from > 1) rest(range.from - 1, (i) => range.from - 1 - i),
        if (_first > 0) SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16), sliver: SliverList.builder(itemCount: _first, itemBuilder: (_, i) => part(_first - 1 - i))),
        SliverPadding(
          key: _here,
          padding: EdgeInsets.fromLTRB(16, 8, 16, open && range.to < sura.count ? 0 : 32),
          sliver: SliverList.builder(itemCount: _parts.length - _first, itemBuilder: (_, i) => part(_first + i)),
        ),
        if (open && range.to < sura.count) rest(sura.count - range.to, (i) => range.to + 1 + i),
      ],
    );
  }

  static const _here = ValueKey('here');
}

class _Failed extends StatelessWidget {
  const _Failed({required this.why, required this.onAgain});
  final String why;
  final VoidCallback onAgain;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: Measure(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(context.t('fail_$why'), style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 20),
                FilledButton(onPressed: onAgain, child: Text(context.t('retry'))),
              ]),
            ),
          ),
        ),
      );
}

class _Result extends StatefulWidget {
  const _Result({required this.recital, required this.text, required this.onAgain, required this.next, required this.onNext});
  final Recital recital;
  final RangeText text;
  final VoidCallback onAgain;
  final Range next;
  final ValueChanged<Range> onNext;
  @override
  State<_Result> createState() => _ResultState();
}

class _ResultState extends State<_Result> {
  late final List<ValueNotifier<Mark>> _marks = [for (final m in widget.recital.judged!.state) ValueNotifier(m)];
  late final _mended = widget.recital.mended;
  late final _parts = partsOf(widget.text);

  int _count(bool Function(Mark) f) => _marks.where((m) => f(m.value)).length;

  Future<void> _open(int i) async {
    final m = _marks[i].value;
    if (!m.off && !_mended.contains(i)) return;
    final app = context.read<AppState>(), t = Theme.of(context), word = widget.text.spots[i].word.plain;
    final tries = widget.recital.judged!.words[i].tries;
    final right = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: t.colorScheme.surface,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewPaddingOf(c).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(word, textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: TextStyle(fontFamily: quranFont, fontSize: 36, height: 1.9, color: t.colorScheme.onSurface)),
          Text(m.good ? tx(app.lang, 'w_mended') : m == Mark.miss ? tx(app.lang, 'w_miss') : tx(app.lang, 'w_heard', {'w': tries.map((x) => x.txt).join('، ')}), textAlign: TextAlign.center, style: t.textTheme.bodyLarge),
          if (m == Mark.near) Text(tx(app.lang, 'w_near'), textAlign: TextAlign.center, style: t.textTheme.bodySmall),
          const SizedBox(height: 16),
          FilledButton(key: const Key('word-right'), onPressed: () => Navigator.pop(c, true), child: Text(tx(app.lang, 'w_right'))),
          const SizedBox(height: 8),
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tx(app.lang, 'w_wrong'))),
        ]),
      ),
    );
    if (right != true || !mounted) return;
    setState(() {
      _mended.remove(i);
      if (m.off) _marks[i].value = Mark.soft;
    });
    app.record(widget.text, [for (final x in _marks) x.value], {...widget.recital.helped, ..._mended}, seen: widget.recital.seen);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), t = Theme.of(context), tones = Tones.of(context);
    final ok = _count((m) => m.good), miss = _count((m) => m == Mark.miss), bad = _count((m) => m == Mark.bad), near = _count((m) => m == Mark.near), left = _count((m) => m == Mark.none);
    final said = _marks.length - left, hints = widget.recital.helped.length;
    Widget box(int n, String key, Color? c) => Expanded(
          child: Column(children: [
            Text('$n', style: t.textTheme.headlineSmall?.copyWith(color: n == 0 ? t.colorScheme.onSurfaceVariant : c)),
            Text(context.t(key), textAlign: TextAlign.center, style: t.textTheme.bodySmall),
          ]),
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(app.rangeText(widget.text.range)),
        actions: [TextButton(key: const Key('done'), onPressed: () => Navigator.of(context).pop(), child: Text(context.t('done'))), const SizedBox(width: 8)],
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView.builder(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), itemCount: said == 0 ? 1 : 1 + _parts.length, itemBuilder: (context, n) {
              if (n > 0) {
                final (from, to) = _parts[n - 1];
                return Measure(child: PassageView(key: ValueKey(from), text: widget.text, marks: _marks, size: app.size, hidden: left > 0 && app.hide, mended: _mended, onTap: _open, from: from, to: to));
              }
              return Measure(
                child: said == 0
                    ? EmptyNote(icon: Icons.hearing_disabled_rounded, title: context.t('r_none'), body: context.t('r_none_body'))
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(context.t(left == 0 && ok == said && _mended.isEmpty ? 'r_all' : 'r_some'), key: const Key('result-title'), style: t.textTheme.headlineSmall),
                        const SizedBox(height: 4),
                        Text(
                          '${context.t('r_line', {'g': ok, 'n': said})}${left > 0 ? context.t('r_left', {'n': left}) : ''}${hints > 0 ? context.t('r_hints', {'n': hints}) : ''}${_mended.isEmpty ? '' : context.t('r_mended', {'n': _mended.length})}.',
                          style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
                        ),
                        if (widget.recital.seen.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('r_seen'), key: const Key('seen-note'), style: t.textTheme.bodySmall)),
                        const SizedBox(height: 16),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              box(ok, 'c_ok', tones.good),
                              box(miss, 'c_miss', tones.bad),
                              box(bad, 'c_bad', tones.bad),
                              box(near, 'c_near', tones.near),
                            ]),
                          ),
                        ),
                        if (miss + bad + near + _mended.length > 0) Padding(padding: const EdgeInsets.only(top: 14), child: Text(context.t('r_tap'), style: t.textTheme.bodySmall)),
                        const SizedBox(height: 10),
                      ]),
              );
            }),
          ),
          Foot(
            child: Row(children: [
                OutlinedButton(key: const Key('again'), onPressed: widget.onAgain, child: Text(context.t('again'))),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: const Key('next'),
                    onPressed: () => widget.onNext(widget.next),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t('next_go', {'r': app.rangeText(widget.next)}))),
                  ),
                ),
              ]),
          ),
        ]),
      ),
    );
  }
}
