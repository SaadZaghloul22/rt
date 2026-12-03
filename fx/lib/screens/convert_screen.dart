import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../core/fx_math.dart';
import '../core/theme.dart';
import '../data/currencies.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class ConvertScreen extends StatefulWidget {
  const ConvertScreen({super.key});
  @override
  State<ConvertScreen> createState() => ConvertScreenState();
}

class ConvertScreenState extends State<ConvertScreen> with AutomaticKeepAliveClientMixin {
  final amount = TextEditingController(text: '1000');
  int days = 30;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = context.watch<AppState>();
    final lang = s.lang;
    final rates = s.rates?.values ?? const <String, double>{};
    final from = s.from, to = s.to;
    final a = parseNum(amount.text) ?? 0;
    final out = convert(a, from, to, rates);
    final r = rate(from, to, rates);
    final cf = curOf(from), ct = curOf(to);
    final scheme = Theme.of(context).colorScheme;

    // trend from the daily log (cross rate to/from), when both currencies are in it
    final series = <double>[];
    if (s.history.isNotEmpty) {
      final last = s.history.last.day;
      for (final d in s.history) {
        if (d.day.isBefore(last.subtract(Duration(days: days)))) continue;
        final x = rate(from, to, d.fx);
        if (x != null) series.add(x);
      }
      if (r != null && series.isNotEmpty) series.add(r);
    }

    return Scaffold(
      appBar: AppBar(title: Text(context.t('app'))),
      body: RefreshIndicator(
        onRefresh: s.refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (s.errorKey != null) ErrorBanner(context.t(s.errorKey!)),
            TextField(
              key: const Key('amount'),
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              decoration: InputDecoration(labelText: context.t('amount'), suffixText: from),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: CurrencyButton(key: const Key('from'), code: from, label: context.t('from'), onPicked: (c) => s.setPair(c, to))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: IconButton.filledTonal(
                  key: const Key('swap'),
                  tooltip: context.t('swap'),
                  onPressed: () => s.setPair(to, from),
                  icon: const Icon(Icons.swap_horiz),
                ),
              ),
              Expanded(child: CurrencyButton(key: const Key('to'), code: to, label: context.t('to'), onPicked: (c) => s.setPair(from, c))),
            ]),
            const SizedBox(height: 14),
            Container(
              key: const Key('result'),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: [Color(0xFF13744F), AppColors.navy, AppColors.navyDeep],
                ),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${fmt(a, cf.decimals)} ${cf.name(lang)} =',
                    style: TextStyle(color: Colors.white.withValues(alpha: .8), fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: out == null ? '—' : fmt(out, ct.decimals), style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800)),
                      TextSpan(text: '  ${ct.code}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    ]),
                    style: const TextStyle(color: Colors.white, height: 1.2),
                  ),
                ),
                const SizedBox(height: 6),
                if (r != null)
                  Text(
                    context.t('rate_line').replaceAll('{a}', from).replaceAll('{b}', to).replaceAll('{r}', fmtRate(r)),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(color: Colors.white.withValues(alpha: .85), fontWeight: FontWeight.w700),
                  ),
                if (s.rates != null)
                  Text('${context.t('updated')}: ${dateTime(s.rates!.updatedAt, lang)}',
                      style: TextStyle(color: Colors.white.withValues(alpha: .7), fontSize: 12)),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: IconButton(
                    tooltip: context.t('share'),
                    color: Colors.white,
                    icon: const Icon(Icons.share_outlined),
                    onPressed: out == null
                        ? null
                        : () async {
                            await SharePlus.instance.share(ShareParams(
                                text: '${fmt(a, cf.decimals)} $from = ${fmt(out, ct.decimals)} $to\n'
                                    '1 $from = ${fmtRate(r!)} $to\n${context.tr('app')}'));
                            await StorePrompts.maybeAskReview();
                          },
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: Text(context.t('trend'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(value: 7, label: Text(context.t('w'))),
                  ButtonSegment(value: 30, label: Text(context.t('m'))),
                  ButtonSegment(value: 365, label: Text(context.t('y'))),
                ],
                selected: {days},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setState(() => days = v.first),
              ),
            ]),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: series.length < 3
                    ? SizedBox(height: 60, child: Center(child: Text(context.t('trend_na'))))
                    : Column(children: [
                        LineChart(series),
                        const SizedBox(height: 8),
                        Row(children: [
                          _Stat(context.t('high'), fmtRate(series.reduce((x, y) => x > y ? x : y))),
                          _Stat(context.t('low'), fmtRate(series.reduce((x, y) => x < y ? x : y))),
                          _Stat(context.t('change'), '${((series.last / series.first - 1) * 100).toStringAsFixed(2)}%'),
                        ]),
                      ]),
              ),
            ),
            const SizedBox(height: 16),
            Text(context.t('favorites'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Card(
              child: Column(children: [
                for (final code in s.favorites.where((c) => c != from))
                  ListTile(
                    dense: true,
                    leading: Text(curOf(code).flag, style: const TextStyle(fontSize: 22)),
                    title: Text(curOf(code).name(lang), style: const TextStyle(fontWeight: FontWeight.w700)),
                    trailing: Text(
                      '${fmt(convert(a, from, code, rates) ?? 0, curOf(code).decimals)} $code',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    onTap: () => s.setPair(from, code),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            Text(context.t('disclaimer'), style: TextStyle(fontSize: 12, height: 1.6, color: scheme.onSurface.withValues(alpha: .6))),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(label, style: const TextStyle(fontSize: 12)),
          Text(value, textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
      );
}
