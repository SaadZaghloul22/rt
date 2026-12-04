import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/tariff_store.dart';
import '../data/tariffs.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../state/bill_input.dart';
import '../widgets/bill_card.dart';
import '../widgets/common.dart';
import '../widgets/region_picker.dart';

class PricesScreen extends StatelessWidget {
  const PricesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final store = context.watch<TariffStore>();
    final book = store.book;
    final lang = app.lang;
    if (book == null) return const Padding(padding: EdgeInsets.all(16), child: SkeletonList());
    final region = book.region(app.regionId);
    final now = DateTime.now();
    final cur = region.currency(lang);

    return ListView(
      key: const Key('prices-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Card(
          child: ListTile(
            onTap: () => showRegionPicker(context),
            leading: Text(region.flag, style: const TextStyle(fontSize: 26)),
            title: Text(region.name(lang), style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(region.provider(lang)),
            trailing: const Icon(Icons.expand_more),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Text(context.t('updated_at', {'d': dateText(book.updated, lang)}),
                style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .65))),
          ),
          TextButton.icon(
            key: const Key('refresh-prices'),
            icon: store.refreshing
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh, size: 18),
            label: Text(context.t(store.refreshing ? 'checking' : 'check_now')),
            onPressed: store.refreshing
                ? null
                : () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final ok = await store.refresh();
                    messenger.showSnackBar(SnackBar(content: Text(tx(lang, ok ? 'up_to_date' : 'offline'))));
                  },
          ),
        ]),
        for (final u in Utility.values)
          if (region.has(u)) ...[
            SectionTitle(context.t(u == Utility.power ? 'power' : 'water')),
            for (final t in region.ordered(now, u)) ...[
              _TariffCard(region: region, tariff: t, lang: lang, currency: cur, now: now),
              const SizedBox(height: 10),
            ],
          ],
      ],
    );
  }
}

class _TariffCard extends StatelessWidget {
  final Region region;
  final Tariff tariff;
  final String lang, currency;
  final DateTime now;
  const _TariffCard({required this.region, required this.tariff, required this.lang, required this.currency, required this.now});

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: .62);
    final unit = unitLabel(tariff.unit, lang);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(tariff.label(lang), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            if (tariff.activeOn(now))
              Badge2(context.t('active'), AppColors.slab(0))
            else if (tariff.upcomingOn(now))
              Badge2(context.t('upcoming'), AppColors.gold)
            else
              Badge2(context.t('old'), Colors.grey),
          ]),
          Text(context.t('from_date', {'d': dateText(tariff.from, lang)}), style: TextStyle(fontSize: 12, color: muted)),
          for (final p in tariff.profiles) ...[
            if (tariff.profiles.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 2),
                child: Text(p.name(lang), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
              ),
            for (final g in p.groups) ...[
              if (p.groups.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 2),
                  child: Text(
                    g.max != null
                        ? context.t('group_upto', {'n': fmtInt(g.max!), 'u': unit})
                        : context.t('group_above', {'n': fmtInt(p.groups[p.groups.length - 2].max ?? 0), 'u': unit}),
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary),
                  ),
                ),
              for (final (i, s) in g.slabs.indexed)
                _slabRow(context, p, s, i == 0 ? 0 : g.slabs[i - 1].to ?? 0, g.max, unit),
            ],
            for (final x in p.surcharges) _kv(context, x.name(lang), '${rateText(x.rate, currency)}/$unit'),
          ],
          if (tariff.surcharges.isNotEmpty || tariff.hasFixed || region.vat > 0) const Divider(height: 18),
          for (final s in tariff.surcharges)
            _kv(context, s.name(lang), '${rateText(s.rate, currency)}/$unit', sub: s.editable ? context.t('fuel_editable') : null),
          if (tariff.fixed.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(tariff.fixedLabel(lang), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ),
            for (final f in tariff.fixed) _kv(context, f.name(lang), '${fmt(f.amount)} $currency'),
            if (tariff.profiles.any((p) => p.fixedMult != 1))
              Text(tariff.note(lang), style: TextStyle(fontSize: 11.5, color: muted)),
          ],
          _kv(context, context.t('vat_label'),
              region.vat > 0 ? '${fmt(region.vat)}%' : (region.optionalVat > 0 ? '0 / ${fmt(region.optionalVat)}%' : context.t('no_vat'))),
          if (tariff.source.isNotEmpty)
            TextButton.icon(
              icon: const Icon(Icons.verified_outlined, size: 18),
              label: Text(context.t('source')),
              onPressed: () => openLink(tariff.source),
            ),
        ]),
      ),
    );
  }

  Widget _slabRow(BuildContext context, Profile p, Slab s, double from, double? max, String unit) {
    final per = s.perDay ? ' ${context.t('per_day')}' : '';
    final to = s.to ?? max;
    final label = to != null
        ? context.t('slab_line', {'from': fmtInt(from), 'to': fmtInt(to), 'u': unit})
        : from == 0
            ? context.t('all_units')
            : context.t('slab_line_open', {'from': fmtInt(from), 'u': unit});
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SlabDot(rateRank(p, s.rate)),
        const SizedBox(width: 8),
        Expanded(child: Text('$label$per', style: const TextStyle(fontSize: 13.5))),
        Text('${rateText(s.rate, currency)}/$unit', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
      ]),
    );
  }

  Widget _kv(BuildContext context, String k, String v, {String? sub}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(k, style: const TextStyle(fontSize: 13)),
              if (sub != null) Text(sub, style: const TextStyle(fontSize: 11)),
            ]),
          ),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        ]),
      );
}
