import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../quran/quran.dart';
import '../state/app_state.dart';
import '../state/drill.dart';
import '../state/recital.dart' show Phase;
import '../widgets/common.dart';
import '../widgets/passage_view.dart';
import 'start.dart';

/// Learning new verses by repeating them while the words disappear.
class DrillScreen extends StatefulWidget {
  const DrillScreen({super.key, required this.range});
  final Range range;
  @override
  State<DrillScreen> createState() => _DrillScreenState();
}

class _DrillScreenState extends State<DrillScreen> with WidgetsBindingObserver {
  late final AppState app = context.read<AppState>();
  late final RangeText text = RangeText(app.quran, widget.range);
  late Drill d;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _begin(app.drillRange == widget.range ? app.drillPiece : 0);
  }

  void _begin(int piece) {
    d = Drill(ear: app.ear, vocab: app.vocab, text: text, start: piece, onSlip: app.slipped, onPiece: (p) => p >= d.all.length ? app.drillDone() : app.drillAt(widget.range, p))..addListener(_changed);
    app.drillRange == widget.range ? null : scheduleMicrotask(() => app.drillAt(widget.range, 0)); // not while the screen is being built
    unawaited(d.start());
  }

  Object? _at;
  void _changed() {
    if (!mounted) return;
    final at = (d.piece, d.rung);
    if (at != _at && _scroll.hasClients) _scroll.jumpTo(0);
    _at = at;
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && d.phase == Phase.listening) Navigator.of(context).pop(); // the microphone is silent in the background; his place is kept
  }

  void _retry() {
    final p = d.piece;
    d.dispose();
    setState(() => _begin(p));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    d.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        onPopInvokedWithResult: (did, _) {
          if (did && d.phase == Phase.listening && d.piece > 0) say(tx(app.lang, 'd_kept'));
        },
        child: d.phase == Phase.done
            ? _done(context)
            : d.phase == Phase.failed
                ? Scaffold(
                    appBar: AppBar(),
                    body: SafeArea(
                      child: Measure(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Text(context.t('fail_${d.error}'), style: Theme.of(context).textTheme.titleLarge),
                            const SizedBox(height: 20),
                            FilledButton(onPressed: _retry, child: Text(context.t('retry'))),
                          ]),
                        ),
                      ),
                    ),
                  )
                : _learning(context),
      );

  Widget _learning(BuildContext context) {
    final t = Theme.of(context), s = t.colorScheme, on = d.phase == Phase.listening, size = context.select<AppState, double>((a) => a.size);
    final line = !on
        ? 'opening'
        : d.tooQuiet
            ? 'quiet'
            : d.went == false
                ? 'd_slip'
                : d.went == true
                    ? 'd_ok'
                    : 'go_on';
    return Scaffold(
      appBar: AppBar(title: Text(app.rangeText(widget.range)), actions: const [AlertButton(), SizedBox(width: 6)]),
      body: SafeArea(
        child: Column(children: [
          Measure(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('piece_of', {'a': d.piece + 1, 'b': d.all.length}), key: const Key('piece'), style: t.textTheme.bodySmall),
                const SizedBox(height: 8),
                // one bar for every step of this piece, as long as the times it is said
                Row(children: [
                  for (final (i, r) in d.rungs.indexed) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(flex: r.times, child: Fill(r.index < d.rung.index ? 1 : r == d.rung ? d.done / r.times : 0, height: 8, strong: true)),
                  ],
                ]),
                const SizedBox(height: 12),
                Text(context.t('do_${d.rung.name}'), key: const Key('rung'), style: t.textTheme.titleLarge),
                Row(children: [
                  Expanded(
                    child: Text('${context.t('time_of', {'a': d.done + 1, 'b': d.rung.times})}. ${context.t(line)}', key: const Key('drill-line'), style: t.textTheme.bodyMedium?.copyWith(color: d.went == false ? s.error : s.onSurfaceVariant)),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(width: 56, child: ValueListenableBuilder(valueListenable: d.level, builder: (_, v, _) => Fill(v, height: 8))),
                ]),
              ]),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              child: Measure(child: PassageView(text: text, marks: d.live, size: size * 1.08, from: d.now.from, to: d.now.to, cover: d.hidden, pale: true)),
            ),
          ),
          Foot(
            child: Row(children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('drill-show'),
                  onPressed: on && d.rung != Rung.read ? d.show : null,
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t(d.peek ? 'd_hide' : 'd_show'))),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton(key: const Key('drill-skip'), onPressed: on ? d.skip : null, child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t('d_skip'))))),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _done(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: Measure(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: EmptyNote(
                icon: Icons.task_alt_rounded,
                title: context.t('d_done', {'r': app.rangeText(widget.range)}),
                body: context.t('d_done_body'),
                below: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  FilledButton.icon(
                    key: const Key('drill-recite'),
                    icon: const Icon(Icons.mic_none_rounded),
                    label: Text(context.t('d_recite')),
                    onPressed: () {
                      final nav = Navigator.of(context), c = nav.context;
                      nav.pop();
                      startRecital(c, widget.range);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t('d_later'))),
                ]),
              ),
            ),
          ),
        ),
      );
}
