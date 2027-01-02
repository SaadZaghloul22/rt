import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../quran/quran.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'start.dart';

/// Choosing the verses of one sura, then reciting them or ([learn]) learning them.
Future<void> showRange(BuildContext context, Range range, {Range? within, bool learn = false}) async {
  final app = context.read<AppState>();
  app.ear.open(renew: true).catchError((_) {}); // ready by the time he presses start
  final picked = await showModalBottomSheet<(Range, bool)>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (_) => ChangeNotifierProvider.value(value: app, child: _Sheet(range: _fit(app, range), within: within, learn: learn)),
  );
  if (picked == null || !context.mounted) return;
  await (picked.$2 ? startDrill(context, picked.$1) : startRecital(context, picked.$1));
}

Range _fit(AppState app, Range r) => RangeText.fits(app.quran, r, AppState.mostWords) ? r : app.stretch(r.s, r.from);

class _Sheet extends StatefulWidget {
  const _Sheet({required this.range, this.within, this.learn = false});
  final bool learn;
  final Range range;
  final Range? within;
  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  late Range r = widget.range;
  late bool learn = widget.learn;

  int get _most => learn ? AppState.mostNew : AppState.mostWords;

  void _learn(AppState app) => setState(() {
        learn = true;
        if (!RangeText.fits(app.quran, r, _most)) r = app.stretch(r.s, r.from, words: 40);
      });

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), t = Theme.of(context);
    final first = widget.within?.from ?? 1, last = widget.within?.to ?? app.quran.sura(r.s).count;
    final words = RangeText.countWords(app.quran, r), long = words > _most;
    final whole = Range(r.s, first, last), after = r.to < last ? app.stretch(r.s, r.to + 1, words: learn ? 40 : 90) : null;
    final next = after == null || after.to <= last ? after : Range(after.s, after.from, last);
    Widget pick(String label, String key, int value, int from, int to, ValueChanged<int> set) => Expanded(
          child: PickField(key: Key('sheet-$key'), title: label, value: value, from: from, to: to, label: (i) => '$i', onPicked: set),
        );
    Widget turn(int by, IconData icon, String key) {
      final s = AppState.step(r.s, by);
      return IconButton(
        key: Key('sheet-$key'),
        tooltip: context.t(key, {'s': app.suraName(s)}),
        icon: Icon(icon),
        onPressed: () => setState(() => r = learn ? app.stretch(s, 1, words: 40) : app.hop(r, by)),
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewPaddingOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (widget.within == null)
          Row(children: [
            turn(-1, Icons.chevron_left_rounded, 'prev_sura'),
            Expanded(
              child: Semantics(
                button: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    final v = await pickFrom(context, value: r.s, from: 1, to: 114, label: (i) => '$i. ${app.suraName(i)}');
                    if (v != null && mounted) setState(() => r = app.stretch(v, 1, words: learn ? 40 : 90));
                  },
                  child: SizedBox(
                    height: 52,
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(app.suraName(r.s), key: const Key('sheet-name'), style: t.textTheme.headlineSmall))),
                      const Icon(Icons.arrow_drop_down_rounded),
                    ]),
                  ),
                ),
              ),
            ),
            turn(1, Icons.chevron_right_rounded, 'next_sura'),
          ])
        else
          Text(app.suraName(r.s), style: t.textTheme.headlineSmall),
        const SizedBox(height: 14),
        Row(children: [
          pick(context.t('from'), 'from', r.from, first, last, (v) => setState(() => r = Range(r.s, v, v > r.to ? app.stretch(r.s, v).to.clamp(v, last) : r.to))),
          const SizedBox(width: 12),
          pick(context.t('to'), 'to', r.to, r.from, last, (v) => setState(() => r = Range(r.s, r.from, v))),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (r != whole && RangeText.fits(app.quran, whole, _most))
            ActionChip(label: Text(widget.within == null ? context.t('whole') : app.rangeText(whole)), onPressed: () => setState(() => r = whole)),
          if (next != null) ActionChip(label: Text('${context.t('next_part')} (${next.from}–${next.to})'), onPressed: () => setState(() => r = next)),
        ]),
        const SizedBox(height: 10),
        Text(
          long
              ? context.t(learn ? 'too_long_new' : 'too_long', {'n': _most})
              : learn
                  ? context.t('learn_how')
                  : context.t('words', {'n': words, 'm': (words / 55).ceil()}),
          style: t.textTheme.bodySmall?.copyWith(color: long ? t.colorScheme.error : null),
        ),
        if (!learn)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.t('hide'), style: t.textTheme.bodyLarge),
            value: app.hide,
            onChanged: app.setHide,
          )
        else
          const SizedBox(height: 10),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('sheet-go'),
            icon: Icon(learn ? Icons.repeat_rounded : Icons.mic_none_rounded),
            label: Text(context.t(!learn ? 'start' : r == app.drillRange && app.drillPiece > 0 ? 'learn_on' : 'learn_start')),
            onPressed: long ? null : () => Navigator.of(context).pop((r, learn)),
          ),
        ),
        if (!learn) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(key: const Key('sheet-learn'), icon: const Icon(Icons.repeat_rounded, size: 20), label: Text(context.t('learn')), onPressed: () => _learn(app)),
          ),
        ],
      ]),
    );
  }
}
