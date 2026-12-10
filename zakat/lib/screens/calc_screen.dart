import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../engine/zakat.dart';
import '../l10n/strings.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'result_screen.dart';

class CalcScreen extends StatelessWidget {
  const CalcScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final h = app.holdings;
    final cur = app.country.currency;
    final g = context.t('grams_unit');

    List<Widget> goldFields(bool worn) => [
          for (final k in karats)
            NumField(
              key: ValueKey('${worn ? 'w' : 's'}$k'),
              fieldKey: Key('gold-${worn ? 'worn' : 'saved'}-$k'),
              value: (worn ? h.goldWorn : h.goldSaved)[k] ?? 0,
              label: context.t('karat', {'k': '$k'}),
              suffix: g,
              onChanged: (v) => app.setGold(worn, k, v),
            ),
        ];

    Widget field(String f, String label, {String? suffix}) => NumField(
          key: ValueKey(f),
          fieldKey: Key('f-$f'),
          value: h.value(f),
          label: label,
          suffix: suffix ?? cur,
          onChanged: (v) => app.setField(f, v),
        );

    return ListView(
      key: const Key('calc-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        const RateCard(),
        const PricesCard(),
        const SizedBox(height: 12),
        GroupCard(
          icon: Icons.payments_outlined,
          title: context.t('g_money'),
          subtitle: context.t('g_money_sub'),
          children: [field('cash', context.t('f_cash')), field('bank', context.t('f_bank')), field('deposits', context.t('f_deposits'))],
        ),
        const SizedBox(height: 12),
        GroupCard(icon: Icons.savings_outlined, title: context.t('g_gold'), subtitle: context.t('g_gold_sub'), children: goldFields(false)),
        const SizedBox(height: 12),
        GroupCard(
          icon: Icons.diamond_outlined,
          title: context.t('g_jewelry'),
          subtitle: context.t(app.jewelry ? 'g_jewelry_sub_on' : 'g_jewelry_sub_off'),
          children: goldFields(true),
        ),
        const SizedBox(height: 12),
        GroupCard(
          icon: Icons.circle_outlined,
          title: context.t('g_silver'),
          subtitle: context.t('g_silver_sub'),
          children: [field('silver', context.t('f_silver'), suffix: g)],
        ),
        const SizedBox(height: 12),
        GroupCard(
          icon: Icons.trending_up,
          title: context.t('g_invest'),
          subtitle: context.t('g_invest_sub'),
          children: [
            field('stocks', context.t('f_stocks')),
            field('trade', context.t('f_trade')),
            field('receivables', context.t('f_receivables')),
            field('other', context.t('f_other')),
          ],
        ),
        const SizedBox(height: 12),
        GroupCard(
          icon: Icons.remove_circle_outline,
          title: context.t('g_deduct'),
          subtitle: context.t('g_deduct_sub'),
          children: [field('debts', context.t('f_debts')), field('bills', context.t('f_bills'))],
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          key: const Key('calc-btn'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          icon: const Icon(Icons.calculate),
          label: Text(context.t('calculate')),
          onPressed: () {
            FocusManager.instance.primaryFocus?.unfocus();
            final r = app.result;
            if (r == null) {
              messengerKey.currentState?.showSnackBar(SnackBar(content: Text(context.tr('no_prices_calc'))));
              return;
            }
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ResultScreen()));
          },
        ),
        const SizedBox(height: 4),
        TextButton.icon(
          key: const Key('clear-btn'),
          icon: const Icon(Icons.delete_sweep_outlined),
          label: Text(context.t('clear_all')),
          onPressed: h.isEmpty
              ? null
              : () {
                  final before = app.holdings;
                  app.clearHoldings();
                  messengerKey.currentState?.showSnackBar(SnackBar(
                    content: Text(context.tr('cleared')),
                    action: SnackBarAction(label: context.tr('undo'), onPressed: () => app.restoreHoldings(before)),
                  ));
                },
        ),
      ],
    );
  }
}

/// Today's gram prices and the nisab in the chosen currency.
class PricesCard extends StatelessWidget {
  const PricesCard({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final c = app.country;
    final p = app.prices;
    final loading = app.priceState == PriceState.loading;
    String m(double v) => moneyCur(v, c.decimals, c.currency);

    Widget row(String label, String value, {bool strong = false, Key? key}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: .85)))),
            Text(value, key: key, style: TextStyle(fontSize: strong ? 17 : 14, fontWeight: FontWeight.w800, color: Colors.white)),
          ]),
        );

    final status = app.manual
        ? context.t('manual_prices')
        : app.quote != null
            ? context.t('updated', {'t': DateFormat.MMMd(app.lang).add_jm().format(app.quote!.at)})
            : '';

    return Container(
      key: const Key('prices-card'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(colors: [cs.primary, Color.lerp(cs.primary, Colors.black, .35)!], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: InkWell(
              key: const Key('country-btn'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => pickCountry(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Text(c.flag, style: const TextStyle(fontSize: 20)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text('${c.name(app.lang)} · ${c.currency}',
                        overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                  ),
                  const Icon(Icons.arrow_drop_down, color: Colors.white),
                ]),
              ),
            ),
          ),
          if (loading)
            const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)))
          else
            IconButton(
              key: const Key('refresh-btn'),
              tooltip: context.t('refresh'),
              icon: const Icon(Icons.refresh, color: Colors.white),
              onPressed: app.refreshPrices,
            ),
          IconButton(
            key: const Key('edit-prices'),
            tooltip: context.t('edit_prices'),
            icon: const Icon(Icons.edit_outlined, color: Colors.white),
            onPressed: () => editPrices(context),
          ),
        ]),
        const SizedBox(height: 4),
        if (p != null && p.valid) ...[
          row(context.t('gold_gram'), m(p.gold24), key: const Key('gold-price')),
          row(context.t('silver_gram'), m(p.silver)),
          const Divider(color: Colors.white24, height: 14),
          row(context.t(app.basis == NisabBasis.gold ? 'nisab_gold' : 'nisab_silver'), m(nisabValue(p, app.basis)), strong: true, key: const Key('nisab-value')),
          if (status.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(status, style: TextStyle(fontSize: 11.5, color: Colors.white.withValues(alpha: .7))),
            ),
        ] else ...[
          Text(context.t(loading ? 'loading_prices' : 'prices_failed'), style: const TextStyle(color: Colors.white, height: 1.5)),
          if (!loading)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => editPrices(context),
                icon: const Icon(Icons.edit_outlined),
                label: Text(context.t('enter_prices')),
              ),
            ),
        ],
      ]),
    );
  }
}

/// Lets the user type gold and silver gram prices (e.g. from a local shop).
Future<void> editPrices(BuildContext context) async {
  final app = context.read<AppState>();
  final p = app.prices;
  String start(double? v) => v == null ? '' : plain(double.parse(v.toStringAsFixed(app.country.decimals)));
  final r = await showDialog<_PriceEdit>(
    context: context,
    builder: (_) => _PricesDialog(gold: start(p?.gold24), silver: start(p?.silver), currency: app.country.currency, manual: app.manual),
  );
  if (r == null) return;
  if (r.live) {
    app.clearManualPrices();
    app.refreshPrices();
  } else if (r.gold != null && r.gold! > 0 && r.silver != null && r.silver! > 0) {
    app.setManualPrices(r.gold!, r.silver!);
  } else {
    messengerKey.currentState?.showSnackBar(SnackBar(content: Text(tx(app.lang, 'prices_invalid'))));
  }
}

class _PriceEdit {
  const _PriceEdit({this.gold, this.silver, this.live = false});
  final double? gold, silver;
  final bool live;
}

class _PricesDialog extends StatefulWidget {
  const _PricesDialog({required this.gold, required this.silver, required this.currency, required this.manual});
  final String gold, silver, currency;
  final bool manual;

  @override
  State<_PricesDialog> createState() => _PricesDialogState();
}

class _PricesDialogState extends State<_PricesDialog> {
  late final _gold = TextEditingController(text: widget.gold);
  late final _silver = TextEditingController(text: widget.silver);

  @override
  void dispose() {
    _gold.dispose();
    _silver.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.t('edit_prices')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            key: const Key('manual-gold'),
            controller: _gold,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: context.t('gold_gram'), suffixText: widget.currency),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('manual-silver'),
            controller: _silver,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: context.t('silver_gram'), suffixText: widget.currency),
          ),
        ]),
        actions: [
          if (widget.manual) TextButton(onPressed: () => Navigator.pop(context, const _PriceEdit(live: true)), child: Text(context.t('use_live'))),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
          FilledButton(
            key: const Key('manual-save'),
            onPressed: () => Navigator.pop(context, _PriceEdit(gold: parseNum(_gold.text), silver: parseNum(_silver.text))),
            child: Text(context.t('save')),
          ),
        ],
      );
}
