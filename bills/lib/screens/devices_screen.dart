import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/appliances.dart';
import '../data/tariff_store.dart';
import '../data/tariffs.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../state/bill_input.dart';
import '../widgets/common.dart';

class DevicesScreen extends StatelessWidget {
  final VoidCallback onUseInCalc;
  const DevicesScreen({super.key, required this.onUseInCalc});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final book = context.watch<TariffStore>().book;
    final lang = app.lang;
    const days = 30;
    final total = app.appliances.fold(0.0, (a, x) => a + x.kwh(days));
    Region? region;
    Tariff? tariff;
    Bill? bill;
    if (book != null) {
      region = book.region(app.regionId);
      tariff = selectedTariff(app, region, null, Utility.power);
      if (tariff != null) bill = BillCalculator.compute(region, tariff, inputFor(app, region, tariff, total));
    }
    final cur = region?.currency(lang) ?? '';
    // Each appliance's share of the energy part of the bill, by its share of kWh.
    double costOf(Appliance a) => total <= 0 || bill == null ? 0 : (bill.energy + bill.surchargeTotal) * a.kwh(days) / total;

    return ListView(
      key: const Key('devices-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        Text(context.t('devices_sub'), style: const TextStyle(height: 1.6)),
        const SizedBox(height: 12),
        if (app.appliances.isEmpty)
          EmptyState(icon: Icons.ac_unit, text: context.t('no_devices'))
        else ...[
          Card(
            color: AppColors.indigo,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('devices_total'), style: TextStyle(color: Colors.white.withValues(alpha: .8), fontSize: 13)),
                Text('${fmtInt(total)} ${context.t('kwh_unit')}',
                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                if (bill != null)
                  Text('≈ ${money(bill.total, cur, region!.decimals)}', style: const TextStyle(color: AppColors.gold, fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                FilledButton.icon(
                  key: const Key('use-in-calc'),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: AppColors.ink),
                  icon: const Icon(Icons.calculate_outlined),
                  label: Text(context.t('use_in_calc')),
                  onPressed: () {
                    app.setKwh(fmtInt(total).replaceAll(',', ''));
                    app.setUtility(Utility.power);
                    onUseInCalc();
                  },
                ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          for (final (i, a) in app.appliances.indexed) ...[
            _ApplianceTile(
              a: a,
              index: i,
              kwh: a.kwh(days),
              cost: bill == null ? null : money(costOf(a), cur, region!.decimals),
              share: total > 0 ? a.kwh(days) / total : 0,
            ),
            const SizedBox(height: 8),
          ],
        ],
        const SizedBox(height: 8),
        NoteBox(context.t('devices_note')),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('add-device'),
          icon: const Icon(Icons.add),
          label: Text(context.t('add_device')),
          onPressed: () => showApplianceSheet(context),
        ),
      ],
    );
  }
}

class _ApplianceTile extends StatelessWidget {
  final Appliance a;
  final int index;
  final double kwh, share;
  final String? cost;
  const _ApplianceTile({required this.a, required this.index, required this.kwh, required this.cost, required this.share});

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final p = presetOf(a.kind);
    final name = a.name.isNotEmpty ? a.name : (lang == 'en' ? p.en : p.ar);
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: .6);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => showApplianceSheet(context, index: index),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(children: [
            Row(children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.gold.withValues(alpha: .18),
                child: Icon(p.icon, color: Theme.of(context).colorScheme.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.qty > 1 ? '$name × ${a.qty}' : name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  Text('${fmtInt(a.watts)} W · ${fmt(a.hours)} h', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12, color: muted)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(context.t('per_month', {'k': fmtInt(kwh)}), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                if (cost != null) Text(context.t('share_of_bill', {'v': cost!}), style: TextStyle(fontSize: 12, color: muted)),
              ]),
            ]),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: share.clamp(0, 1),
                minHeight: 6,
                color: AppColors.gold,
                backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Adds a new appliance, or edits the one at [index].
Future<void> showApplianceSheet(BuildContext context, {int? index}) async {
  final app = context.read<AppState>();
  final existing = index == null ? null : app.appliances[index];
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => ChangeNotifierProvider.value(
      value: app,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: _ApplianceForm(existing: existing, index: index),
      ),
    ),
  );
}

class _ApplianceForm extends StatefulWidget {
  final Appliance? existing;
  final int? index;
  const _ApplianceForm({this.existing, this.index});

  @override
  State<_ApplianceForm> createState() => _ApplianceFormState();
}

class _ApplianceFormState extends State<_ApplianceForm> {
  late String kind = widget.existing?.kind ?? appliancePresets.first.kind;
  late final name = TextEditingController(text: widget.existing?.name ?? '');
  late final watts = TextEditingController(text: fmtInt(widget.existing?.watts ?? appliancePresets.first.watts).replaceAll(',', ''));
  late final hours = TextEditingController(text: fmt(widget.existing?.hours ?? appliancePresets.first.hours));
  late int qty = widget.existing?.qty ?? 1;

  @override
  void dispose() {
    name.dispose();
    watts.dispose();
    hours.dispose();
    super.dispose();
  }

  void pick(AppliancePreset p) => setState(() {
        kind = p.kind;
        watts.text = fmtInt(p.watts).replaceAll(',', '');
        hours.text = fmt(p.hours);
      });

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lang = app.lang;
    final w = parseNum(watts.text), h = parseNum(hours.text);
    final valid = w != null && w > 0 && h != null && h > 0 && h <= 24;
    final preview = valid ? Appliance(kind: kind, watts: w, hours: h, qty: qty).kwh(30) : null;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.existing == null)
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final p in appliancePresets)
                ChoiceChip(
                  avatar: Icon(p.icon, size: 16),
                  label: Text(lang == 'en' ? p.en : p.ar),
                  selected: p.kind == kind,
                  onSelected: (_) => pick(p),
                ),
            ]),
          const SizedBox(height: 12),
          TextField(controller: name, decoration: InputDecoration(labelText: context.t('device_name'))),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                key: const Key('watts-field'),
                controller: watts,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: context.t('watts')),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: hours,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: context.t('hours')),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Text(context.t('qty'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const Spacer(),
            IconButton.outlined(onPressed: qty > 1 ? () => setState(() => qty--) : null, icon: const Icon(Icons.remove)),
            SizedBox(width: 40, child: Text('$qty', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            IconButton.outlined(onPressed: qty < 50 ? () => setState(() => qty++) : null, icon: const Icon(Icons.add)),
          ]),
          if (preview != null) ...[
            const SizedBox(height: 8),
            Text(context.t('per_month', {'k': fmt(preview)}), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
          const SizedBox(height: 12),
          Row(children: [
            if (widget.index != null)
              TextButton.icon(
                icon: const Icon(Icons.delete_outline),
                label: Text(context.t('delete')),
                onPressed: () {
                  app.removeAppliance(widget.index!);
                  Navigator.pop(context);
                },
              ),
            const Spacer(),
            FilledButton(
              key: const Key('device-done'),
              onPressed: !valid
                  ? null
                  : () {
                      final a = Appliance(kind: kind, name: name.text.trim(), watts: w, hours: h, qty: qty);
                      if (widget.index == null) {
                        app.addAppliance(a);
                      } else {
                        app.updateAppliance(widget.index!, a);
                      }
                      Navigator.pop(context);
                    },
              child: Text(context.t('done')),
            ),
          ]),
        ]),
      ),
    );
  }
}
