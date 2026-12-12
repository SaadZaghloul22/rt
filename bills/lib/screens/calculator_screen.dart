import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme.dart';
import '../data/tariff_store.dart';
import '../data/tariffs.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../state/bill_input.dart';
import '../widgets/bill_card.dart';
import '../widgets/common.dart';
import '../widgets/region_picker.dart';
import 'settings_screen.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  final kwh = TextEditingController();
  final prev = TextEditingController();
  final curr = TextEditingController();
  final days = TextEditingController();
  final other = TextEditingController();
  final customFixed = TextEditingController();
  final kwhFocus = FocusNode();
  bool meterMode = false;
  String? readingError;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    kwh.text = app.amount;
    days.text = '${app.days}';
    if (app.otherFees > 0) other.text = fmt(app.otherFees);
    if (app.customFixed != null) customFixed.text = fmt(app.customFixed!);
  }

  @override
  void dispose() {
    for (final c in [kwh, prev, curr, days, other, customFixed]) {
      c.dispose();
    }
    kwhFocus.dispose();
    super.dispose();
  }

  void _readMeter(AppState app) {
    final a = parseNum(prev.text), b = parseNum(curr.text);
    setState(() => readingError = null);
    if (a == null || b == null) return;
    if (b < a) {
      setState(() => readingError = context.tr('reading_error'));
      return;
    }
    app.setAmount(app.utility, fmt(b - a).replaceAll(',', ''));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final store = context.watch<TariffStore>();
    final book = store.book;
    if (book == null) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        if (store.failed) EmptyState(icon: Icons.error_outline, text: context.t('load_error')) else const SkeletonList(),
      ]);
    }
    // Keep the field in step when another tab fills the usage or the utility changes.
    if (!kwhFocus.hasFocus && kwh.text != app.amount) {
      kwh.value = TextEditingValue(text: app.amount, selection: TextSelection.collapsed(offset: app.amount.length));
    }
    final lang = app.lang;
    final region = book.region(app.regionId);
    final now = DateTime.now();
    final utility = app.utility;
    final tariff = selectedTariff(app, region, now);
    final k = AppState.key(region.id, utility);

    final header = <Widget>[
      _Hero(region: region, lang: lang),
      const SizedBox(height: 12),
      SegmentedButton<Utility>(
        key: const Key('utility'),
        segments: [
          ButtonSegment(value: Utility.power, icon: const Icon(Icons.bolt), label: Text(context.t('power'))),
          ButtonSegment(value: Utility.water, icon: const Icon(Icons.water_drop_outlined), label: Text(context.t('water'))),
        ],
        selected: {utility},
        onSelectionChanged: (s) {
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() {
            meterMode = false;
            prev.clear();
            curr.clear();
            readingError = null;
          });
          app.setUtility(s.first);
        },
      ),
    ];

    if (tariff == null) {
      final withWater = [for (final r in book.regions) if (r.has(utility)) r];
      return ListView(
        key: const Key('calc-list'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          ...header,
          const SizedBox(height: 16),
          NoteBox(context.t('no_water', {'r': region.name(lang)}), icon: Icons.water_drop_outlined),
          const SizedBox(height: 8),
          for (final r in withWater)
            ListTile(
              leading: Text(r.flag, style: const TextStyle(fontSize: 24)),
              title: Text(r.name(lang)),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => app.setRegion(r.id),
            ),
        ],
      );
    }

    final cur = region.currency(lang);
    final dec = region.decimals;
    final unit = unitLabel(tariff.unit, lang);
    final profile = tariff.profile(app.profileByRegion[k]);
    final needsDays = tariff.fixedProrate || profile.groups.any((g) => g.slabs.any((s) => s.perDay));
    final value = parseNum(app.amount);
    final bill = value == null ? null : BillCalculator.compute(region, tariff, inputFor(app, region, tariff, value));
    final next = upcomingAfter(region, tariff, now);
    final ordered = region.ordered(now, utility);
    final fixedIds = [for (final f in tariff.fixed) f.id, if (tariff.fixedCustom && tariff.fixed.isNotEmpty) Tariff.customFixedId];
    final fixedSel = fixedIds.contains(app.fixedByRegion[k]) ? app.fixedByRegion[k]! : (fixedIds.isEmpty ? null : fixedIds.first);
    final showCustomFixed = tariff.fixedCustom && (tariff.fixed.isEmpty || fixedSel == Tariff.customFixedId);

    return ListView(
      key: const Key('calc-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        ...header,
        const SizedBox(height: 8),
        _OfficialNote(),
        if (ordered.length > 1) ...[
          SectionTitle(context.t('tariff')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in ordered)
              ChoiceChip(
                key: Key('tariff-${t.id}'),
                selected: t.id == tariff.id,
                onSelected: (_) => app.setTariff(k, t.activeOn(now) ? null : t.id),
                label: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(child: Text(t.label(lang), overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 6),
                  if (t.activeOn(now))
                    Badge2(context.t('active'), AppColors.slab(0))
                  else if (t.upcomingOn(now))
                    Badge2(context.t('upcoming'), AppColors.gold)
                  else
                    Badge2(context.t('old'), Colors.grey),
                ]),
              ),
          ]),
        ],
        if (tariff.profiles.length > 1) ...[
          SectionTitle(context.t('customer_type')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in tariff.profiles)
              ChoiceChip(
                key: Key('profile-${p.id}'),
                selected: p.id == profile.id,
                label: Text(p.name(lang)),
                onSelected: (_) => app.setProfile(k, p.id),
              ),
          ]),
        ],
        const SizedBox(height: 16),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, icon: Icon(utility == Utility.power ? Icons.bolt : Icons.water_drop_outlined), label: Text(context.t('mode_kwh'))),
            ButtonSegment(value: true, icon: const Icon(Icons.speed), label: Text(context.t('mode_meter'))),
          ],
          selected: {meterMode},
          onSelectionChanged: (s) => setState(() => meterMode = s.first),
        ),
        const SizedBox(height: 12),
        if (!meterMode)
          TextField(
            key: const Key('kwh-field'),
            controller: kwh,
            focusNode: kwhFocus,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            decoration: InputDecoration(
              labelText: context.t('kwh_label', {'u': unit}),
              hintText: context.t('kwh_hint'),
              prefixIcon: Icon(utility == Utility.power ? Icons.bolt : Icons.water_drop, color: utility == Utility.power ? AppColors.gold : AppColors.calm),
              suffixText: unit,
            ),
            onChanged: (v) => app.setAmount(utility, v),
          )
        else
          Row(children: [
            Expanded(
              child: TextField(
                key: const Key('prev-field'),
                controller: prev,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: context.t('prev_reading')),
                onChanged: (_) => _readMeter(app),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: const Key('curr-field'),
                controller: curr,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: context.t('curr_reading'), errorText: readingError),
                onChanged: (_) => _readMeter(app),
              ),
            ),
          ]),
        if (meterMode && value != null) ...[
          const SizedBox(height: 6),
          Text('= ${fmt(value)} $unit', style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
        if (needsDays || tariff.hasFixed) const SizedBox(height: 12),
        if (needsDays || tariff.hasFixed)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (needsDays)
              SizedBox(
                width: 110,
                child: TextField(
                  key: const Key('days-field'),
                  controller: days,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: context.t('days')),
                  onChanged: (s) {
                    final d = parseNum(s);
                    if (d != null && d >= 1) app.setDays(d.round());
                  },
                ),
              ),
            if (needsDays && tariff.hasFixed) const SizedBox(width: 10),
            if (tariff.fixed.isNotEmpty)
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: Key('fixed-${tariff.id}'),
                  initialValue: fixedSel,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: tariff.fixedLabel(lang)),
                  items: [
                    for (final f in tariff.fixed)
                      DropdownMenuItem(
                        value: f.id,
                        child: Text('${f.name(lang)} · ${fmt(f.amount * profile.fixedMult)} $cur', overflow: TextOverflow.ellipsis),
                      ),
                    if (tariff.fixedCustom) DropdownMenuItem(value: Tariff.customFixedId, child: Text(context.t('other_fixed'))),
                  ],
                  onChanged: (v) => v == null ? null : app.setFixed(k, v),
                ),
              )
            else if (showCustomFixed)
              Expanded(child: _customFixedField(app, tariff.fixedLabel(lang), cur)),
          ]),
        if (showCustomFixed && tariff.fixed.isNotEmpty) ...[
          const SizedBox(height: 10),
          _customFixedField(app, context.t('fixed_amount'), cur),
        ],
        if (needsDays) ...[
          const SizedBox(height: 4),
          Text(context.t('days_note'), style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .6))),
        ],
        const SizedBox(height: 8),
        _ExtraFees(tariff: tariff, profile: profile, other: other, currency: cur, unit: unit),
        if (region.optionalVat > 0 && profile.vat == null)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.t('add_vat', {'p': fmt(region.optionalVat)})),
            subtitle: Text(context.t('add_vat_sub')),
            value: app.vatOn.contains(region.id),
            onChanged: (v) => app.setVatOn(region.id, v),
          ),
        const SizedBox(height: 12),
        if (bill == null)
          NoteBox(context.t('enter_kwh', {'u': unit}), icon: utility == Utility.power ? Icons.bolt : Icons.water_drop_outlined)
        else ...[
          BillCard(bill: bill, region: region, lang: lang, profile: profile, unit: unit),
          if (next != null) ...[
            const SizedBox(height: 10),
            _CompareNext(region: region, now: tariff, next: next, bill: bill),
          ],
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                key: const Key('save-btn'),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: Text(context.t('save')),
                onPressed: () {
                  app.saveBill(SavedBill(
                    at: DateTime.now(),
                    regionId: region.id,
                    tariffId: tariff.id,
                    kwh: bill.kwh,
                    total: bill.total,
                    days: bill.days,
                    utility: utility,
                  ));
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('saved'))));
                  StorePrompts.maybeAskReview();
                },
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.share_outlined),
              label: Text(context.t('share')),
              onPressed: () => SharePlus.instance.share(ShareParams(
                text: context.tr('share_text', {
                  'what': context.tr(utility == Utility.power ? 'what_power' : 'what_water'),
                  'region': region.name(lang),
                  'kwh': fmt(bill.kwh),
                  'u': unit,
                  'total': money(bill.total, cur, dec),
                }),
              )),
            ),
          ]),
          const SizedBox(height: 10),
          _Budget(key: ValueKey('budget-$k'), region: region, tariff: tariff, unit: unit),
        ],
        const SizedBox(height: 16),
        if (tariff.note(lang).isNotEmpty) ...[
          NoteBox(tariff.note(lang)),
          const SizedBox(height: 8),
        ],
        if (tariff.source.isNotEmpty)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: const Icon(Icons.verified_outlined),
            title: Text(context.t('source')),
            subtitle: Text(Uri.parse(tariff.source).host, textDirection: TextDirection.ltr),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => openLink(tariff.source),
          ),
        NoteBox(context.t('disclaimer'), icon: Icons.gavel_outlined, color: AppColors.warn),
      ],
    );
  }

  Widget _customFixedField(AppState app, String label, String cur) => TextField(
        controller: customFixed,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label, hintText: context.t('fixed_custom_hint'), suffixText: cur),
        onChanged: (s) => app.setCustomFixed(parseNum(s)),
      );
}

/// How many units a monthly budget buys under the current settings.
class _Budget extends StatefulWidget {
  final Region region;
  final Tariff tariff;
  final String unit;
  const _Budget({super.key, required this.region, required this.tariff, required this.unit});

  @override
  State<_Budget> createState() => _BudgetState();
}

class _BudgetState extends State<_Budget> {
  final c = TextEditingController();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final budget = parseNum(c.text);
    String? result;
    if (budget != null && budget > 0) {
      final base = inputFor(app, widget.region, widget.tariff, 0);
      final units = BillCalculator.kwhForBudget(widget.region, widget.tariff, base, budget);
      result = units <= 0 ? context.t('budget_none') : context.t('budget_result', {'n': fmtInt(units), 'u': widget.unit});
    }
    return Card(
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: const Key('budget'),
          leading: const Icon(Icons.savings_outlined),
          title: Text(context.t('budget_title'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          children: [
            TextField(
              key: const Key('budget-field'),
              controller: c,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: context.t('budget_hint'), suffixText: widget.region.currency(app.lang)),
              onChanged: (_) => setState(() {}),
            ),
            if (result != null) ...[
              const SizedBox(height: 10),
              Text(result, key: const Key('budget-result'), style: const TextStyle(fontWeight: FontWeight.w800)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final Region region;
  final String lang;
  const _Hero({required this.region, required this.lang});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(colors: [AppColors.indigo, AppColors.indigoDeep], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.bolt, color: AppColors.gold, size: 28),
          const SizedBox(width: 6),
          Expanded(
            child: Text(context.t('hero_title'),
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
          ),
        ]),
        const SizedBox(height: 2),
        Text(context.t('hero_sub'), style: TextStyle(color: Colors.white.withValues(alpha: .8), fontSize: 13, height: 1.5)),
        const SizedBox(height: 12),
        Material(
          color: Colors.white.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: const Key('region-btn'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => showRegionPicker(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                Text(region.flag, style: const TextStyle(fontSize: 24)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(region.name(lang), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15.5)),
                    Text(region.provider(lang),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 12)),
                  ]),
                ),
                const Icon(Icons.expand_more, color: Colors.white),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _ExtraFees extends StatelessWidget {
  final Tariff tariff;
  final Profile profile;
  final TextEditingController other;
  final String currency, unit;
  const _ExtraFees({required this.tariff, required this.profile, required this.other, required this.currency, required this.unit});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 4),
        childrenPadding: const EdgeInsets.only(bottom: 8),
        title: Text(context.t('more_fees'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
        children: [
          for (final s in [...tariff.surcharges, ...profile.surcharges])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _SurchargeField(
                  key: ValueKey('${tariff.id}/${s.id}'), tariff: tariff, s: s, currency: currency, unit: unit, value: app.surcharge(tariff.id, s.id) ?? s.rate),
            ),
          TextField(
            controller: other,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: context.t('other_fees'), suffixText: currency),
            onChanged: (v) => app.setOtherFees(parseNum(v) ?? 0),
          ),
        ],
      ),
    );
  }
}

class _SurchargeField extends StatefulWidget {
  final Tariff tariff;
  final Surcharge s;
  final String currency, unit;
  final double value;
  const _SurchargeField({super.key, required this.tariff, required this.s, required this.currency, required this.unit, required this.value});

  @override
  State<_SurchargeField> createState() => _SurchargeFieldState();
}

class _SurchargeFieldState extends State<_SurchargeField> {
  late final c = TextEditingController(text: NumberFormatHelper.plain(widget.value));

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final lang = app.lang;
    return TextField(
      controller: c,
      enabled: widget.s.editable,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: widget.s.name(lang),
        helperText: widget.s.editable ? context.t('fuel_editable') : null,
        suffixText: '${widget.currency}/${widget.unit}',
        suffixIcon: IconButton(
          tooltip: context.t('reset'),
          icon: const Icon(Icons.restart_alt, size: 20),
          onPressed: () {
            c.text = NumberFormatHelper.plain(widget.s.rate);
            app.setSurcharge(widget.tariff.id, widget.s.id, null);
          },
        ),
      ),
      onChanged: (v) => app.setSurcharge(widget.tariff.id, widget.s.id, parseNum(v)),
    );
  }
}

class NumberFormatHelper {
  static String plain(double v) {
    final s = v.toStringAsFixed(4);
    return s.contains('.') ? s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '') : s;
  }
}

class _CompareNext extends StatelessWidget {
  final Region region;
  final Tariff now, next;
  final Bill bill;
  const _CompareNext({required this.region, required this.now, required this.next, required this.bill});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lang = app.lang;
    final cur = region.currency(lang);
    final nb = BillCalculator.compute(region, next, inputFor(app, region, next, bill.kwh));
    final diff = nb.total - bill.total;
    final pct = bill.total > 0 ? diff / bill.total * 100 : 0.0;
    final up = diff > 0;
    return Card(
      key: const Key('compare-card'),
      color: AppColors.gold.withValues(alpha: .12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(up ? Icons.trending_up : Icons.trending_down, color: up ? AppColors.warn : AppColors.slab(0)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('compare_new', {'d': dateText(next.from, lang)}), style: const TextStyle(fontSize: 12.5)),
              Text(money(nb.total, cur, region.decimals), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text(
                context.t('compare_diff', {'v': '${up ? '+' : ''}${money(diff, cur, region.decimals)}', 'p': '${up ? '+' : ''}${pct.toStringAsFixed(1)}'}),
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: up ? AppColors.warn : AppColors.slab(0)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}


/// Says plainly that the app is independent, and leads to the official sources behind every price.
class _OfficialNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      key: const Key('official-note'),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 6),
      decoration: BoxDecoration(color: c.primary.withValues(alpha: .07), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.gavel_outlined, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(context.t('disclaimer'), style: const TextStyle(fontSize: 12.5, height: 1.55))),
        ]),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            key: const Key('official-sources'),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
            icon: const Icon(Icons.verified_outlined, size: 18),
            label: Text(context.t('official_sources')),
          ),
        ),
      ]),
    );
  }
}
