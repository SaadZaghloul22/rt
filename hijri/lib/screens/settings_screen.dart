import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/links.dart';
import '../l10n/strings.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

const langNames = {'ar': 'العربية', 'en': 'English', 'ur': 'اردو', 'id': 'Indonesia', 'tr': 'Türkçe', 'fr': 'Français'};

Future<void> reportProblem(BuildContext context, String details) async {
  final lang = context.read<AppState>().lang;
  final uri = Uri(
    scheme: 'mailto',
    path: developerEmail,
    query: 'subject=${Uri.encodeComponent(tx(lang, 'report_subject'))}&body=${Uri.encodeComponent('$details\n\n')}',
  );
  var ok = false;
  try {
    ok = await launchUrl(uri);
  } catch (_) {}
  if (!ok) messengerKey.currentState?.showSnackBar(SnackBar(content: Text('${tx(lang, 'no_mail')} $developerEmail')));
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(context.t('settings'))),
      body: ListView(
        key: const Key('settings-list'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionTitle(context.t('language')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in langNames.entries)
              ChoiceChip(key: Key('lang-${e.key}'), label: Text(e.value), selected: app.lang == e.key, onSelected: (_) => app.setLang(e.key)),
          ]),
          SectionTitle(context.t('theme')),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              key: const Key('theme-switch'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, label: Text(context.t('theme_system'))),
                ButtonSegment(value: 1, label: Text(context.t('theme_light'))),
                ButtonSegment(value: 2, label: Text(context.t('theme_dark'))),
              ],
              selected: {app.themeMode},
              onSelectionChanged: (s) => app.setTheme(s.first),
            ),
          ),
          SectionTitle(context.t('about')),
          Text(context.t('about_body'), style: const TextStyle(height: 1.75)),
          const SizedBox(height: 10),
          NoteBox(context.t('calendar_src')),
          const SizedBox(height: 8),
          const Divider(),
          ListTile(
            key: const Key('rate-app'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.star_rate_rounded, color: Color(0xFFC9A04E)),
            title: Text(context.t('rate')),
            subtitle: Text(context.t('rate_sub')),
            onTap: rateApp,
          ),
          ListTile(
            key: const Key('share-app'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.ios_share),
            title: Text(context.t('share_app')),
            onTap: () => SharePlus.instance.share(ShareParams(text: context.tr('share_app_text', {'url': storeUrl}))),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.flag_outlined),
            title: Text(context.t('report')),
            onTap: () => reportProblem(context, '${app.lang} · v$appVersion'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(context.t('privacy')),
            onTap: () => openLink(privacyUrl),
          ),
          const SizedBox(height: 8),
          Center(child: Text(context.t('version', {'v': appVersion}), style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}
