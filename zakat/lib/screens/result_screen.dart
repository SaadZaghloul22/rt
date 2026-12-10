import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../core/links.dart';
import '../core/theme.dart';
import '../engine/zakat.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'settings_screen.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool savedOnce = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => StorePrompts.success());
  }

  String _shareText(AppState app, ZakatResult r) {
    final c = app.country;
    String m(double v) => moneyCur(v, c.decimals, c.currency);
    final lang = app.lang;
    final b = StringBuffer()
      ..writeln(tx(lang, 'share_title'))
      ..writeln('${tx(lang, 'net')}: ${m(r.net)}')
      ..writeln('${tx(lang, 'nisab')}: ${m(r.nisab)}')
      ..writeln(r.due ? '${tx(lang, 'zakat_due')}: ${m(r.zakat)}' : tx(lang, 'not_due_short'))
      ..writeln()
      ..write(tx(lang, 'share_app_text', {'url': storeUrl}));
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final r = app.result;
    final c = app.country;
    final cs = Theme.of(context).colorScheme;
    String m(double v) => moneyCur(v, c.decimals, c.currency);

    if (r == null) {
      return Scaffold(appBar: AppBar(title: Text(context.t('result'))), body: Center(child: Text(context.t('no_prices_calc'))));
    }

    final pct = pctText(r.rate);

    Widget line(String label, String value, {bool bold = false, Color? color, Key? key}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: 14, fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
            Text(value, key: key, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: color)),
          ]),
        );

    return Scaffold(
      appBar: AppBar(title: Text(context.t('result'))),
      body: ListView(
        key: const Key('result-list'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Container(
            key: const Key('result-hero'),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                colors: r.due ? [cs.primary, Color.lerp(cs.primary, Colors.black, .35)!] : [AppColors.calm, Color.lerp(AppColors.calm, Colors.black, .35)!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(children: [
              Text(context.t(r.due ? 'zakat_due' : 'not_due'), style: TextStyle(color: Colors.white.withValues(alpha: .9), fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              FittedBox(
                child: Text(
                  r.due ? m(r.zakat) : '0 ${c.currency}',
                  key: const Key('zakat-amount'),
                  style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                r.due
                    ? context.t('due_line', {'p': pct})
                    : r.net == 0
                        ? context.t('nothing_entered')
                        : context.t('short_line', {'v': m(r.shortOfNisab)}),
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withValues(alpha: .85), fontSize: 13, height: 1.5),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(children: [
                for (final p in r.parts) line(context.t('part_${p.key}'), m(p.value)),
                if (r.parts.isEmpty) line(context.t('assets'), m(0)),
                const Divider(height: 18),
                line(context.t('assets'), m(r.assets), bold: true),
                if (r.deductions > 0) line(context.t('deductions'), '− ${m(r.deductions)}', color: AppColors.warn),
                line(context.t('net'), m(r.net), bold: true, key: const Key('net-value')),
                line(context.t(app.basis == NisabBasis.gold ? 'nisab_gold' : 'nisab_silver'), m(r.nisab)),
                line(context.t('rate_label'), pct),
              ]),
            ),
          ),
          if (r.goldPureGrams > 0) ...[
            const SizedBox(height: 10),
            NoteBox(context.t('pure_gold_note', {'g': gramsText(r.goldPureGrams)}), icon: Icons.savings_outlined),
          ],
          if (r.jewelryValue > 0 && !r.jewelryCounted) ...[
            const SizedBox(height: 10),
            NoteBox(context.t('jewelry_excluded', {'v': m(r.jewelryValue)}), icon: Icons.diamond_outlined),
          ],
          if (app.year == YearType.solar) ...[
            const SizedBox(height: 10),
            NoteBox(context.t('solar_note'), icon: Icons.wb_sunny_outlined),
          ],
          const SizedBox(height: 10),
          NoteBox(context.t('hawl_note'), icon: Icons.event_repeat),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                key: const Key('save-btn'),
                icon: Icon(savedOnce ? Icons.check : Icons.bookmark_add_outlined),
                label: Text(context.t(savedOnce ? 'saved' : 'save')),
                onPressed: savedOnce
                    ? null
                    : () {
                        app.save(r);
                        setState(() => savedOnce = true);
                        StorePrompts.success();
                      },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('share-btn'),
                icon: const Icon(Icons.ios_share),
                label: Text(context.t('share')),
                onPressed: () async {
                  await SharePlus.instance.share(ShareParams(text: _shareText(app, r)));
                  StorePrompts.success();
                },
              ),
            ),
          ]),
          const SizedBox(height: 8),
          TextButton.icon(
            icon: const Icon(Icons.flag_outlined, size: 18),
            label: Text(context.t('report')),
            onPressed: () => reportProblem(context, _shareText(app, r)),
          ),
          const SizedBox(height: 4),
          NoteBox(context.t('disclaimer'), icon: Icons.gavel_outlined, color: AppColors.warn),
        ],
      ),
    );
  }
}
