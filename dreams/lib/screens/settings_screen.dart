import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../ads/ads.dart';

const appVersion = '1.1.1';
const privacyUrl = 'https://github.com/SaadZaghloul22/azkar/blob/main/docs/PRIVACY-DREAMS.md';
const storeUrl = 'https://play.google.com/store/apps/details?id=com.ahlam.tafsir.dreams';
const openItiUrl = 'https://github.com/OpenITI';
const developerEmail = 'zmezo460@gmail.com';

/// Opens an email to the developer with the AI answer, as Play asks for AI apps.
Future<void> reportAi(BuildContext context, String content) async {
  final subject = context.tr('report_subject');
  final done = context.tr('report_done');
  final messenger = ScaffoldMessenger.of(context);
  final body = '---\n${content.length > 1500 ? content.substring(0, 1500) : content}\n---\n';
  final uri = Uri(
    scheme: 'mailto',
    path: developerEmail,
    query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
  );
  try {
    await launchUrl(uri);
  } catch (_) {}
  messenger.showSnackBar(SnackBar(content: Text(done)));
}

Future<void> openLink(String url) async {
  final uri = Uri.parse(url);
  try {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) await launchUrl(uri);
  } catch (e) {
    debugPrint('link: $e');
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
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
          const SizedBox(height: 12),
          NoteBox(context.t('disclaimer'), icon: Icons.balance_outlined),
          SectionTitle(context.t('sources')),
          Text('• ${context.t('nabulsi_book')}\n• ${context.t('sirin_book')}', style: const TextStyle(height: 1.8)),
          TextButton.icon(
            onPressed: () => openLink(openItiUrl),
            icon: const Icon(Icons.open_in_new, size: 18),
            label: Text(context.t('source_note')),
          ),
          const SizedBox(height: 8),
          const AdabCard(),
          const SizedBox(height: 8),
          const AdabCard(good: true),
          const SizedBox(height: 12),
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
