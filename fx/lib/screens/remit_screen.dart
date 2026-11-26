import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/fx_math.dart';
import '../core/theme.dart';
import '../data/currencies.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class RemitScreen extends StatefulWidget {
  const RemitScreen({super.key});
  @override
  State<RemitScreen> createState() => RemitScreenState();
}

class RemitScreenState extends State<RemitScreen> with AutomaticKeepAliveClientMixin {
  final amount = TextEditingController(text: '2000');
  final fee = TextEditingController(text: '15');
  final margin = TextEditingController(text: '1');
  bool sendMode = true;
  String? src;
  String? dst;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    amount.dispose();
    fee.dispose();
    margin.dispose();
    super.dispose();
  }

  void setCorridor(String a, String b) => setState(() {
        src = a;
        dst = b;
      });

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = context.watch<AppState>();
    final lang = s.lang;
    final from = src ?? s.from, to = dst ?? s.to;
    final rates = s.rates?.values ?? const <String, double>{};
    final market = rate(from, to, rates);
    final cf = curOf(from), ct = curOf(to);
    final a = parseNum(amount.text) ?? 0;
    final f = parseNum(fee.text) ?? 0;
    final m = (parseNum(margin.text) ?? 0).clamp(0, 50).toDouble();
    final q = market == null
        ? null
        : (sendMode
            ? sendQuote(amount: a, marketRate: market, fee: f, marginPercent: m)
            : receiveQuote(target: a, marketRate: market, fee: f, marginPercent: m));
    final scheme = Theme.of(context).colorScheme;
    void upd(String _) => setState(() {});

    Widget line(String k, String v, {bool strong = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(child: Text(context.t(k), style: TextStyle(fontWeight: strong ? FontWeight.w800 : FontWeight.w500))),
            Text(v, textDirection: TextDirection.ltr, style: TextStyle(fontWeight: FontWeight.w800, fontSize: strong ? 17 : 14)),
          ]),
        );

    return Scaffold(
      appBar: AppBar(title: Text(context.t('remit'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Text(context.t('corridors'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final (x, y) in corridors)
              ChoiceChip(
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                label: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('${curOf(x).flag} $x'),
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.arrow_forward, size: 14)),
                    Text('${curOf(y).flag} $y'),
                  ]),
                ),
                selected: from == x && to == y,
                onSelected: (_) => setCorridor(x, y),
              ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: CurrencyButton(code: from, label: context.t('from'), onPicked: (c) => setCorridor(c, to))),
            const SizedBox(width: 10),
            Expanded(child: CurrencyButton(code: to, label: context.t('to'), onPicked: (c) => setCorridor(from, c))),
          ]),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text(context.t('mode_send'))),
              ButtonSegment(value: false, label: Text(context.t('mode_receive'))),
            ],
            selected: {sendMode},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => sendMode = v.first),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('remit-amount'),
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: upd,
            decoration: InputDecoration(
              labelText: context.t(sendMode ? 'send_amount' : 'receive_amount'),
              suffixText: sendMode ? from : to,
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: fee,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: upd,
                decoration: InputDecoration(labelText: context.t('fee'), suffixText: from),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: margin,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: upd,
                decoration: InputDecoration(labelText: context.t('margin'), suffixText: '%'),
              ),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(context.t('margin_hint'), style: TextStyle(fontSize: 12, color: scheme.onSurface.withValues(alpha: .6))),
          ),
          const SizedBox(height: 14),
          if (q == null)
            ErrorBanner(context.t('err_no_rates'))
          else ...[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(colors: [Color(0xFF13744F), AppColors.navy]),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t(sendMode ? 'they_get' : 'you_pay'),
                    style: TextStyle(color: Colors.white.withValues(alpha: .8), fontWeight: FontWeight.w700)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    sendMode ? '${fmt(q.received, ct.decimals)} $to' : '${fmt(q.totalCost, cf.decimals)} $from',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800),
                  ),
                ),
                Text('${context.t('from')} ${cf.name(lang)} ${context.t('to')} ${ct.name(lang)}', style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 12)),
              ]),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  line('market_rate', '1 $from = ${fmtRate(q.marketRate)} $to'),
                  line('applied_rate', '1 $from = ${fmtRate(q.appliedRate)} $to'),
                  line('effective_rate', '1 $from = ${fmtRate(q.effectiveRate)} $to'),
                  Divider(height: 18, color: scheme.outlineVariant),
                  line('you_pay', '${fmt(q.totalCost, cf.decimals)} $from'),
                  line('they_get', '${fmt(q.received, ct.decimals)} $to'),
                  line('cost', '${fmt(q.costVsMarket, cf.decimals)} $from', strong: true),
                ]),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(context.t('disclaimer'), style: TextStyle(fontSize: 12, height: 1.6, color: scheme.onSurface.withValues(alpha: .6))),
        ],
      ),
    );
  }
}
