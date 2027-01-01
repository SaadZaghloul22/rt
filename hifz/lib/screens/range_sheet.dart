import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../quran/quran.dart';
import '../state/app_state.dart';
import 'start.dart';

/// Choosing the verses of one sura, then starting.
Future<void> showRange(BuildContext context, Range range, {Range? within}) async {
  final app = context.read<AppState>();
  app.ear.open().catchError((_) {}); // ready by the time he presses start
  final picked = await showModalBottomSheet<Range>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (_) => ChangeNotifierProvider.value(value: app, child: _Sheet(range: _fit(app, range), within: within)),
  );
  if (picked != null && context.mounted) await startRecital(context, picked);
}

Range _fit(AppState app, Range r) => RangeText.countWords(app.quran, r) <= AppState.mostWords ? r : app.stretch(r.s, r.from);

class _Sheet extends StatefulWidget {
  const _Sheet({required this.range, this.within});
  final Range range;
  final Range? within;
  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  late Range r = widget.range;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), t = Theme.of(context);
    final first = widget.within?.from ?? 1, last = widget.within?.to ?? app.quran.sura(r.s).count;
    final words = RangeText.countWords(app.quran, r), long = words > AppState.mostWords;
    final whole = Range(r.s, first, last), after = r.to < last ? app.stretch(r.s, r.to + 1) : null;
    final next = after == null || after.to <= last ? after : Range(after.s, after.from, last);
    Widget pick(String label, String key, int value, int from, int to, ValueChanged<int> set) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: t.textTheme.bodySmall),
            const SizedBox(height: 4),
            DropdownButtonFormField<int>(
              key: ValueKey('$key-$value-$from-$to'),
              initialValue: value,
              isExpanded: true,
              menuMaxHeight: 380,
              style: t.textTheme.titleMedium,
              items: [for (var i = from; i <= to; i++) DropdownMenuItem(value: i, child: Text('$i'))],
              onChanged: (v) => set(v!),
            ),
          ]),
        );
    Widget turn(int by, IconData icon, String key) {
      final to = app.hop(r, by);
      return IconButton(key: Key('sheet-$key'), tooltip: context.t(key, {'s': app.suraName(to.s)}), icon: Icon(icon), onPressed: () => setState(() => r = to));
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewPaddingOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (widget.within == null)
          Row(children: [
            turn(-1, Icons.chevron_left_rounded, 'prev_sura'),
            Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Text(app.suraName(r.s), key: const Key('sheet-name'), style: t.textTheme.headlineSmall))),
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
          if (r != whole && RangeText.countWords(app.quran, whole) <= AppState.mostWords)
            ActionChip(label: Text(widget.within == null ? context.t('whole') : app.rangeText(whole)), onPressed: () => setState(() => r = whole)),
          if (next != null) ActionChip(label: Text('${context.t('next_part')} (${next.from}–${next.to})'), onPressed: () => setState(() => r = next)),
        ]),
        const SizedBox(height: 10),
        Text(
          long ? context.t('too_long', {'n': AppState.mostWords}) : context.t('words', {'n': words, 'm': (words / 55).ceil()}),
          style: t.textTheme.bodySmall?.copyWith(color: long ? t.colorScheme.error : null),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.t('hide'), style: t.textTheme.bodyLarge),
          value: app.hide,
          onChanged: app.setHide,
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('sheet-go'),
            icon: const Icon(Icons.mic_none_rounded),
            label: Text(context.t('start')),
            onPressed: long ? null : () => Navigator.of(context).pop(r),
          ),
        ),
      ]),
    );
  }
}
