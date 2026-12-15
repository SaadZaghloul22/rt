import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../ads/ads.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    Widget para(String t) => Text(t, style: TextStyle(height: 1.65, color: scheme.onSurfaceVariant));
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(context.t('more_title'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            SectionTitle(context.t('language')),
            SegmentedButton<String>(
              key: const Key('lang'),
              showSelectedIcon: false,
              segments: const [ButtonSegment(value: 'ar', label: Text('العربية')), ButtonSegment(value: 'en', label: Text('English'))],
              selected: {app.lang},
              onSelectionChanged: (s) => app.setLang(s.first),
            ),
            SectionTitle(context.t('theme')),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, label: Text(context.t('system'))),
                ButtonSegment(value: 1, label: Text(context.t('light'))),
                ButtonSegment(value: 2, label: Text(context.t('dark'))),
              ],
              selected: {app.themeMode},
              onSelectionChanged: (s) => app.setTheme(s.first),
            ),
            SectionTitle(context.t('about')),
            para(context.t('about_text')),
            const AdsPrivacyTile(),
            SectionTitle(context.t('privacy_title')),
            para(context.t('privacy_text')),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => openLink(privacyUrl),
                icon: const Icon(Icons.privacy_tip_outlined),
                label: Text(context.t('privacy_link')),
              ),
            ),
            SectionTitle(context.t('sources_title')),
            para(context.t('sources_text')),
            const SizedBox(height: 10),
            Card(
              color: scheme.secondaryContainer.withValues(alpha: .5),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.shield_outlined),
                  const SizedBox(width: 10),
                  Expanded(child: Text(context.t('disclaimer'), style: const TextStyle(height: 1.6))),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.star_outline),
              title: Text(context.t('rate')),
              onTap: () => openLink(storeUrl),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.mail_outline),
              title: Text(context.t('contact')),
              subtitle: const Text(developerEmail, textDirection: TextDirection.ltr),
              onTap: () => openLink('mailto:$developerEmail'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.info_outline),
              title: Text(context.t('version')),
              trailing: const Text(appVersion),
            ),
          ],
        ),
      ),
    );
  }
}
