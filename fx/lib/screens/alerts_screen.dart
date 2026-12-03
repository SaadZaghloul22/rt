import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/fx_math.dart';
import '../core/theme.dart';
import '../l10n/strings.dart';
import '../services/background.dart';
import '../services/store_prompts.dart';
import '../state/alerts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AlertController>();
    final s = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final rates = s.rates?.values ?? const <String, double>{};
    final list = a.alerts.reversed.toList();
    final muted = TextStyle(fontSize: 12, height: 1.6, color: scheme.onSurface.withValues(alpha: .65));
    return Scaffold(
      appBar: AppBar(title: Text(context.t('alerts_title'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-alert'),
        onPressed: () => showAddAlert(context),
        icon: const Icon(Icons.add_alert),
        label: Text(context.t('new_alert'), style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
              child: Column(children: [
                Icon(Icons.notifications_active_outlined, size: 60, color: AppColors.navy.withValues(alpha: .6)),
                const SizedBox(height: 10),
                Text(context.t('no_alerts'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(context.t('no_alerts_body'), textAlign: TextAlign.center, style: muted.copyWith(fontSize: 14)),
              ]),
            ),
          for (final x in list) ...[
            _AlertTile(x: x, now: rate(x.from, x.to, rates)),
            const SizedBox(height: 10),
          ],
          if (list.isNotEmpty) Text(context.t('alerts_note'), style: muted),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.widgets_outlined, size: 18, color: AppColors.navy),
            const SizedBox(width: 8),
            Expanded(child: Text(context.t('widget_tip'), style: muted)),
          ]),
        ],
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({required this.x, required this.now});
  final RateAlert x;
  final double? now;

  @override
  Widget build(BuildContext context) {
    final a = context.read<AlertController>();
    final lang = context.watch<AppState>().lang;
    final scheme = Theme.of(context).colorScheme;
    String fill(String k, Map<String, String> v) => tx(lang, k, v);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(children: [
          Icon(x.above ? Icons.trending_up : Icons.trending_down, color: x.above ? AppColors.up : AppColors.down),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                fill('alert_row', {'a': x.from, 'b': x.to, 't': fmtRate(x.target), 'dir': tx(lang, x.above ? 'above_short' : 'below_short')}),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              if (x.firedAt != null)
                Text(
                  fill('fired_at', {
                    'd': DateFormat('d MMM h:mm a', lang).format(x.firedAt!),
                    'r': x.firedRate == null ? '—' : fmtRate(x.firedRate!),
                  }),
                  style: const TextStyle(fontSize: 12, color: AppColors.up, fontWeight: FontWeight.w700),
                )
              else if (now != null)
                Text(fill('rate_now', {'a': x.from, 'b': x.to, 'r': fmtRate(now!)}),
                    style: TextStyle(fontSize: 12, color: scheme.onSurface.withValues(alpha: .6))),
            ]),
          ),
          Switch(
            value: x.enabled,
            onChanged: (on) async {
              await a.toggle(x.id, on);
              await syncWork(a.anyEnabled);
            },
          ),
          IconButton(
            tooltip: context.t('delete'),
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              await a.remove(x.id);
              await syncWork(a.anyEnabled);
            },
          ),
        ]),
      ),
    );
  }
}

Future<void> showAddAlert(BuildContext context) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _AddAlertSheet(),
  );
  if (ok == true && context.mounted) {
    final msg = context.tr('enable_notif');
    final granted = await Notifier.instance.requestPermission();
    if (!granted && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } else {
      await StorePrompts.maybeAskReview();
    }
  }
}

class _AddAlertSheet extends StatefulWidget {
  const _AddAlertSheet();
  @override
  State<_AddAlertSheet> createState() => _AddAlertSheetState();
}

class _AddAlertSheetState extends State<_AddAlertSheet> {
  late String from;
  late String to;
  bool above = true;
  final target = TextEditingController();

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    from = s.from;
    to = s.to;
    _suggest();
  }

  void _suggest() {
    final s = context.read<AppState>();
    final r = rate(from, to, s.rates?.values ?? const {});
    if (r != null) target.text = fmtRate(r * (above ? 1.01 : .99)).replaceAll(',', '');
  }

  @override
  void dispose() {
    target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final now = rate(from, to, s.rates?.values ?? const {});
    final t = parseNum(target.text);
    String? hint;
    if (t != null && now != null) {
      if (above && t <= now) hint = context.t('hint_above');
      if (!above && t >= now) hint = context.t('hint_below');
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.t('new_alert'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: CurrencyButton(
              key: const Key('alert-from'),
              code: from,
              label: context.t('from'),
              onPicked: (c) => setState(() {
                if (c != to) from = c;
                _suggest();
              }),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: CurrencyButton(
              key: const Key('alert-to'),
              code: to,
              label: context.t('to'),
              onPicked: (c) => setState(() {
                if (c != from) to = c;
                _suggest();
              }),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: true, label: Text(context.t('when_up')), icon: const Icon(Icons.trending_up)),
            ButtonSegment(value: false, label: Text(context.t('when_down')), icon: const Icon(Icons.trending_down)),
          ],
          selected: {above},
          onSelectionChanged: (v) => setState(() {
            above = v.first;
            _suggest();
          }),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('alert-target'),
          controller: target,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: context.t('target_rate'), prefixText: '1 $from = ', suffixText: to),
        ),
        if (now != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(tx(s.lang, 'rate_now', {'a': from, 'b': to, 'r': fmtRate(now)}), style: const TextStyle(fontSize: 13)),
          ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(hint, style: const TextStyle(fontSize: 12, color: AppColors.navy)),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('save-alert'),
          onPressed: t == null || t <= 0
              ? null
              : () async {
                  final a = context.read<AlertController>();
                  await a.add(from: from, to: to, above: above, target: t);
                  await syncWork(true);
                  if (context.mounted) Navigator.pop(context, true);
                },
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          child: Text(context.t('save_alert'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ),
      ]),
    );
  }
}
