import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/fx_math.dart';
import '../core/theme.dart';
import '../data/currencies.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

/// All currencies against the chosen base, with search and favourites.
class RatesScreen extends StatefulWidget {
  const RatesScreen({super.key});
  @override
  State<RatesScreen> createState() => _RatesScreenState();
}

class _RatesScreenState extends State<RatesScreen> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final lang = s.lang;
    final base = s.from;
    final rates = s.rates?.values ?? const <String, double>{};
    final codes = s.codes.where((c) {
      if (c == base) return false;
      if (q.isEmpty) return true;
      final x = curOf(c);
      return c.toLowerCase().contains(q.toLowerCase()) || x.ar.contains(q) || x.en.toLowerCase().contains(q.toLowerCase());
    }).toList();
    return Scaffold(
      appBar: AppBar(title: Text(context.t('rates'))),
      body: RefreshIndicator(
        onRefresh: s.refresh,
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: codes.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(children: [
                  if (s.errorKey != null) ErrorBanner(context.t(s.errorKey!)),
                  CurrencyButton(code: base, label: '1 =', onPicked: (c) => s.setPair(c, s.to)),
                  const SizedBox(height: 8),
                  TextField(
                    decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.t('search')),
                    onChanged: (v) => setState(() => q = v.trim()),
                  ),
                ]),
              );
            }
            final c = curOf(codes[i - 1]);
            final r = rate(base, c.code, rates);
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Text(c.flag, style: const TextStyle(fontSize: 24)),
              title: Text(c.name(lang), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(c.code),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(r == null ? '—' : fmtRate(r), textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w800)),
                IconButton(
                  icon: Icon(s.isFavorite(c.code) ? Icons.star : Icons.star_border,
                      color: s.isFavorite(c.code) ? AppColors.teal : null),
                  onPressed: () => s.toggleFavorite(c.code),
                ),
              ]),
              onTap: () => s.setPair(base, c.code),
            );
          },
        ),
      ),
    );
  }
}
