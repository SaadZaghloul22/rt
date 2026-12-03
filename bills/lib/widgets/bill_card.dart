import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/tariffs.dart';
import '../l10n/strings.dart';
import 'common.dart';

/// Colour rank of a rate among all rates of the profile, cheapest first.
int rateRank(Profile p, double rate) {
  final rates = <double>{for (final g in p.groups) for (final s in g.slabs) s.rate}.toList()..sort();
  final i = rates.indexOf(rate);
  return i < 0 ? 0 : i;
}

class BillCard extends StatelessWidget {
  final Bill bill;
  final Region region;
  final Profile? profile;
  final String lang;
  const BillCard({super.key, required this.bill, required this.region, required this.lang, this.profile});

  @override
  Widget build(BuildContext context) {
    final cur = region.currency(lang);
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: .62);
    final allRates = <double>{for (final l in bill.lines) l.rate}.toList()..sort();
    int rank(double r) => profile != null ? rateRank(profile!, r) : allRates.indexOf(r);

    Widget row(String label, String value, {Widget? lead, String? sub, bool strong = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            if (lead != null) ...[lead, const SizedBox(width: 8)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: TextStyle(fontSize: 13.5, fontWeight: strong ? FontWeight.w800 : FontWeight.w600)),
                if (sub != null) Text(sub, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 11.5, color: muted)),
              ]),
            ),
            Text(value, style: TextStyle(fontSize: 14, fontWeight: strong ? FontWeight.w800 : FontWeight.w700)),
          ]),
        );

    final totalUnits = bill.kwh <= 0 ? 1.0 : bill.kwh;
    return Card(
      key: const Key('bill-card'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.t('total'), style: TextStyle(fontSize: 13, color: muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              money(bill.total, cur),
              key: const Key('bill-total'),
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: scheme.primary, height: 1.2),
            ),
          ),
          Text('${fmt(bill.kwh)} ${context.t('kwh_unit')}', style: TextStyle(fontSize: 13, color: muted)),
          const SizedBox(height: 12),
          if (bill.kwh > 0)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 12,
                child: Row(children: [
                  for (final l in bill.lines)
                    if (l.units > 0)
                      Expanded(
                        flex: (l.units / totalUnits * 1000).round().clamp(1, 1000),
                        child: Container(color: AppColors.slab(rank(l.rate))),
                      ),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          for (final l in bill.lines)
            row(
              l.to.isInfinite
                  ? (l.from == 0 ? context.t('all_units') : context.t('slab_line_open', {'from': fmtInt(l.from)}))
                  : context.t('slab_line', {'from': fmtInt(l.from), 'to': fmtInt(l.to)}),
              money(l.amount, cur),
              lead: SlabDot(rank(l.rate)),
              sub: context.t('units_x_rate', {'u': fmt(l.units), 'r': rateText(l.rate, cur)}),
            ),
          for (final s in bill.surcharges)
            row(s.surcharge.name(lang), money(s.amount, cur),
                lead: const Icon(Icons.local_gas_station_outlined, size: 14),
                sub: context.t('units_x_rate', {'u': fmt(bill.kwh), 'r': rateText(s.rate, cur)})),
          if (bill.fixed > 0)
            row(bill.fixedOption?.name(lang) ?? context.t('fixed'), money(bill.fixed, cur),
                lead: const Icon(Icons.electric_meter_outlined, size: 14),
                sub: bill.fixedOption != null && (bill.fixed - bill.fixedOption!.amount).abs() > .001
                    ? '${fmt(bill.fixedOption!.amount)} × ${bill.days}/30'
                    : null),
          if (bill.other > 0) row(context.t('other_fees'), money(bill.other, cur), lead: const Icon(Icons.receipt_long_outlined, size: 14)),
          if (bill.vat > 0) row(context.t('vat', {'p': fmt(bill.vatRate)}), money(bill.vat, cur), lead: const Icon(Icons.percent, size: 14)),
          const Divider(height: 18),
          row(context.t('total'), money(bill.total, cur), strong: true),
          if (bill.kwh > 0)
            Text(context.t('avg_price', {'v': '${rateText(bill.averagePerKwh, cur)}${context.t('per_kwh')}'}),
                style: TextStyle(fontSize: 12, color: muted)),
          const SizedBox(height: 10),
          if (bill.toNext != null && bill.nextRepricesAll)
            NoteBox(
              context.t('next_reprice', {'n': fmt(bill.toNext!), 'j': money(bill.jump ?? 0, cur)}),
              icon: Icons.warning_amber_rounded,
              color: AppColors.warn,
            )
          else if (bill.toNext != null && bill.nextRate != null)
            NoteBox(
              context.t('next_slab', {'n': fmt(bill.toNext!), 'r': '${rateText(bill.nextRate!, cur)}${context.t('per_kwh')}'}),
              icon: Icons.trending_up,
            )
          else if (bill.kwh > 0 && (profile == null ? bill.lines.length > 1 : {for (final g in profile!.groups) for (final x in g.slabs) x.rate}.length > 1))
            NoteBox(context.t('top_slab'), icon: Icons.trending_up, color: AppColors.warn),
        ]),
      ),
    );
  }
}
