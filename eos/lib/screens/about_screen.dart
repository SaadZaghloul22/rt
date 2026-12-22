import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/eos_math.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../ads/ads.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: .72);
    TextStyle body() => TextStyle(height: 1.7, color: muted);
    Widget title(String k) => Padding(
          padding: const EdgeInsets.fromLTRB(0, 20, 0, 6),
          child: Text(context.t(k), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        );
    return Scaffold(
      appBar: AppBar(title: Text(context.t('about'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Text(context.t('app'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          Text('${context.t('version')} 1.2.2', style: body()),
          title('language'),
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'ar', label: Text('العربية')), ButtonSegment(value: 'en', label: Text('English'))],
            selected: {s.lang},
            showSelectedIcon: false,
            onSelectionChanged: (v) => s.setLang(v.first),
          ),
          title('theme'),
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 0, label: Text(context.t('system'))),
              ButtonSegment(value: 1, label: Text(context.t('light'))),
              ButtonSegment(value: 2, label: Text(context.t('dark'))),
            ],
            selected: {s.themeMode},
            showSelectedIcon: false,
            onSelectionChanged: (v) => s.setThemeMode(v.first),
          ),
          title('gulf_rules'),
          for (final c in Country.values)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ExpansionTile(
                key: Key('rule-${c.name}'),
                leading: Text(countryInfo[c]!.flag, style: const TextStyle(fontSize: 22)),
                title: Text(context.t(c.name), style: const TextStyle(fontWeight: FontWeight.w800)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                children: [Text(context.t('rule_${c.name}'), style: body())],
              ),
            ),
          title('official_sources'),
          for (final (key, url) in officialSources)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                key: Key('src-$key'),
                leading: const Icon(Icons.account_balance_outlined),
                title: Text(context.t(key), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: Text(Uri.decodeFull(url), textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                onLongPress: () => Clipboard.setData(ClipboardData(text: url)),
              ),
            ),
          const SizedBox(height: 10),
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: .5),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline),
                const SizedBox(width: 10),
                Expanded(child: Text(context.t('not_gov'), style: const TextStyle(height: 1.6, fontWeight: FontWeight.w600))),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Text(context.t('sources'), style: body()),
          const SizedBox(height: 10),
          Text(context.t('disclaimer'), style: body()),
          const SizedBox(height: 10),
          const AdsPrivacyTile(),
          Text(context.t('privacy'), style: body()),
        ],
      ),
    );
  }
}
