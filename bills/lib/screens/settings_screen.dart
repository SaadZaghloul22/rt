import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/tariff_store.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../ads/ads.dart';

const appVersion = '1.1.1';
const privacyUrl = 'https://github.com/SaadZaghloul22/azkar/blob/main/docs/PRIVACY-BILLS.md';
const storeUrl = 'https://play.google.com/store/apps/details?id=com.fatoora.kahraba';
const developerEmail = 'zmezo460@gmail.com';

/// Opens an email to the developer about a price that looks wrong.
Future<void> reportPrice(BuildContext context, String region) async {
  final subject = context.tr('report_subject');
  final done = context.tr('report_done');
  final messenger = ScaffoldMessenger.of(context);
  final uri = Uri(
    scheme: 'mailto',
    path: developerEmail,
    query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent('$region\n\n')}',
  );
  try {
    await launchUrl(uri);
  } catch (_) {}
  messenger.showSnackBar(SnackBar(content: Text(done)));
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final book = context.watch<TariffStore>().book;
    final lang = app.lang;
    final sources = <String, String>{};
    for (final r in book?.regions ?? const []) {
      for (final t in r.tariffs) {
        if (t.source.isNotEmpty) sources.putIfAbsent(t.source, () => r.name(lang));
      }
    }
    return Scaffold(
      appBar: AppBar(title: Text(context.t('settings'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionTitle(context.t('language')),
          SegmentedButton<String>(
            key: const Key('lang-switch'),
            segments: const [
              ButtonSegment(value: 'ar', label: Text('العربية')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {app.lang},
            onSelectionChanged: (s) => app.setLang(s.first),
          ),
          SectionTitle(context.t('theme')),
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 0, label: Text(context.t('theme_system'))),
              ButtonSegment(value: 1, label: Text(context.t('theme_light'))),
              ButtonSegment(value: 2, label: Text(context.t('theme_dark'))),
            ],
            selected: {app.themeMode},
            onSelectionChanged: (s) => app.setTheme(s.first),
          ),
          SectionTitle(context.t('about')),
          Text(context.t('about_body'), style: const TextStyle(height: 1.75)),
          const SizedBox(height: 10),
          NoteBox(context.t('disclaimer'), icon: Icons.gavel_outlined),
          SectionTitle(context.t('sources')),
          for (final e in sources.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.verified_outlined),
              title: Text(e.value),
              subtitle: Text(e.key, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 12.5)),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => openLink(e.key),
            ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.flag_outlined),
            title: Text(context.t('report')),
            onTap: () => reportPrice(context, book?.region(app.regionId).name(lang) ?? ''),
          ),
          const AdsPrivacyTile(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(context.t('privacy')),
            onTap: () => openLink(privacyUrl),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.star_rate_rounded),
            title: Text(context.t('rate')),
            onTap: () => openLink(storeUrl),
          ),
          ListTile(
            key: const Key('share-app'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.ios_share),
            title: Text(context.t('share_app')),
            onTap: () => SharePlus.instance.share(ShareParams(text: context.tr('share_app_text', {'url': storeUrl}))),
          ),
          const SizedBox(height: 8),
          Center(child: Text(context.t('version', {'v': appVersion}), style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}
