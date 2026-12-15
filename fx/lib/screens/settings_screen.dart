import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../ads/ads.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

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
      appBar: AppBar(title: Text(context.t('settings'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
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
          title('about'),
          Text('${context.t('app')} — ${context.t('version')} 1.2.0', style: body()),
          const SizedBox(height: 8),
          Text(context.t('sources'), style: body()),
          const SizedBox(height: 8),
          Text(context.t('disclaimer'), style: body()),
          const SizedBox(height: 8),
          const AdsPrivacyTile(),
          Text(context.t('privacy'), style: body()),
        ],
      ),
    );
  }
}
