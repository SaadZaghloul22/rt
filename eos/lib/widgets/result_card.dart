import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../services/store_prompts.dart';
import '../core/eos_math.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';

String serviceText(BuildContext context, Service s) {
  final p = s.parts;
  return '${p.years} ${context.tr('years')} · ${p.months} ${context.tr('months')} · ${p.days} ${context.tr('days')}';
}

String factorText(double f) {
  if (f == 1) return '100%';
  if (f == 0) return '0%';
  if ((f - 1 / 3).abs() < 1e-9) return '1/3 (33.3%)';
  if ((f - 2 / 3).abs() < 1e-9) return '2/3 (66.7%)';
  if ((f - 1 / 2).abs() < 1e-9) return '1/2 (50%)';
  return '${(f * 100).toStringAsFixed(0)}%';
}

/// Plain-text summary for sharing.
String shareText(BuildContext context, Saved s) {
  final g = s.gratuity;
  final cur = context.tr(countryInfo[s.country]!.currency);
  final lang = context.read<AppState>().lang;
  String m(double v) => moneyIn(s.country, v);
  final b = StringBuffer()
    ..writeln('${context.tr('app')} — ${context.tr(s.country.name)}')
    ..writeln('${context.tr('start')}: ${date(s.start, lang)}')
    ..writeln('${context.tr('end')}: ${date(s.end, lang)}')
    ..writeln('${context.tr('service')}: ${serviceText(context, g.service)}')
    ..writeln('${context.tr('wage_${s.country.name}')}: ${m(s.wage)} $cur')
    ..writeln('${context.tr('reason')}: ${context.tr(reasonKey(s.country, s.reason))}')
    ..writeln('${context.tr('gratuity')}: ${m(g.amount)} $cur');
  if (s.leaveDays > 0) b.writeln('${context.tr('leave_pay')}: ${m(s.leave)} $cur');
  b
    ..writeln('${context.tr('total')}: ${m(s.total)} $cur')
    ..writeln()
    ..write(context.tr('disclaimer'));
  return b.toString();
}

class ShareResultButton extends StatelessWidget {
  const ShareResultButton({super.key, required this.saved});
  final Saved saved;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: () async {
          await SharePlus.instance.share(ShareParams(text: shareText(context, saved)));
          await StorePrompts.maybeAskReview();
        },
        icon: const Icon(Icons.share_outlined),
        label: Text(context.t('share')),
      );
}

class ResultCard extends StatelessWidget {
  const ResultCard({super.key, required this.saved});
  final Saved saved;

  @override
  Widget build(BuildContext context) {
    final g = saved.gratuity;
    final scheme = Theme.of(context).colorScheme;
    final cur = context.t(countryInfo[saved.country]!.currency);
    final muted = Colors.white.withValues(alpha: .78);
    String money(double v) => moneyIn(saved.country, v);

    Widget line(String label, String value, {bool strong = false, Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: 14, fontWeight: strong ? FontWeight.w800 : FontWeight.w500))),
            Text(value,
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: strong ? 17 : 15, fontWeight: FontWeight.w800, color: color)),
          ]),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        key: const Key('result-total'),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [Color(0xFF1B5A86), AppColors.navy, AppColors.navyDeep],
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.t('gratuity'), style: TextStyle(color: muted, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: money(g.amount), style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800)),
                TextSpan(text: '  $cur', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ]),
              style: const TextStyle(color: Colors.white, height: 1.2),
            ),
          ),
          const SizedBox(height: 6),
          Text('${context.t('service')}: ${serviceText(context, g.service)}', style: TextStyle(color: muted, fontSize: 13)),
          if (g.notEligibleReason != null)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(context.t(g.notEligibleReason!),
                      style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.5, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          if (g.noteKey != null)
            Container(
              key: const Key('result-extra-note'),
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.lightbulb_outline, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(context.t(g.noteKey!), style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.5)),
                ),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 10),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(children: [
            line(context.t(g.firstKey), '${money(g.firstPart)} $cur'),
            if (g.secondPart > 0) line(context.t(g.secondKey), '${money(g.secondPart)} $cur'),
            line(context.t('full_award'), '${money(g.full)} $cur'),
            if (g.factor != 1) line(context.t('factor'), factorText(g.factor), color: AppColors.warn),
            if (g.capped && g.cap != null) line(context.t('capped'), '${money(g.cap!)} $cur', color: AppColors.warn),
            line(context.t('daily_wage'), '${money(dailyWage(saved.country, saved.wage))} $cur'),
            if (saved.leaveDays > 0) ...[
              Divider(height: 18, color: scheme.outlineVariant),
              line(context.t('gratuity'), '${money(g.amount)} $cur'),
              line('${context.t('leave_pay')} (${saved.leaveDays.toInt()} ${context.t('days')})', '${money(saved.leave)} $cur'),
            ],
            Divider(height: 18, color: scheme.outlineVariant),
            line(context.t('total'), '${money(saved.total)} $cur', strong: true, color: AppColors.teal),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: Text(context.t('result_note'),
                  key: const Key('result-note'),
                  style: TextStyle(fontSize: 11.5, height: 1.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
          ]),
        ),
      ),
    ]);
  }
}
