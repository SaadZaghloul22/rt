import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/strings.dart';
import '../quiz/question.dart';
import '../services/reminder.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../ads/ads.dart';

const appVersion = '1.1.0';
const privacyUrl = 'https://github.com/SaadZaghloul22/azkar/blob/main/docs/PRIVACY-QUDRAT.md';
const storeUrl = 'https://play.google.com/store/apps/details?id=com.qudrat.kammi';
const officialUrl = 'https://www.etec.gov.sa';
const developerEmail = 'zmezo460@gmail.com';

/// Opens an email to the developer with the question that looks wrong.
Future<void> reportQuestion(BuildContext context, Question q) async {
  final subject = context.tr('report_subject');
  final body = '${q.kind}\n${q.text}\n${q.figure ?? ''}\n${q.options.join(' | ')}\n→ ${q.correct}\n${q.explanation}\n\n';
  final uri = Uri(
    scheme: 'mailto',
    path: developerEmail,
    query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
  );
  try {
    await launchUrl(uri);
  } catch (_) {}
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _toggleReminder(BuildContext context, AppState app, bool on, {TimeOfDay? time}) async {
    final messenger = ScaffoldMessenger.of(context);
    final h = time?.hour ?? app.reminderHour, m = time?.minute ?? app.reminderMinute;
    if (!on) {
      app.setReminder(false);
      await Reminder.disable();
      return;
    }
    final ok = await Reminder.enable(
      hour: h,
      minute: m,
      title: tx(app.lang, 'reminder_title'),
      body: tx(app.lang, 'reminder_body', {'g': '${app.dailyGoal}'}),
    );
    if (ok) {
      app.setReminder(true, hour: h, minute: m);
    } else {
      messenger.showSnackBar(SnackBar(content: Text(tx(app.lang, 'reminder_off'))));
    }
  }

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
          if (app.lang == 'ar') ...[
            SectionTitle(context.t('digits')),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text(context.t('digits_en'))),
                ButtonSegment(value: true, label: Text(context.t('digits_ar'))),
              ],
              selected: {app.arabicDigits},
              onSelectionChanged: (s) => app.setArabicDigits(s.first),
            ),
          ],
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
          SectionTitle(context.t('daily_goal')),
          SegmentedButton<int>(
            segments: [for (final g in const [10, 20, 40, 60]) ButtonSegment(value: g, label: Text(context.d('$g')))],
            selected: {app.dailyGoal},
            onSelectionChanged: (s) => app.setGoal(s.first),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('reminder'),
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.notifications_active_outlined),
            title: Text(context.t('reminder')),
            subtitle: app.reminderOn
                ? Text(context.d(context.t('reminder_sub', {'t': TimeOfDay(hour: app.reminderHour, minute: app.reminderMinute).format(context)})))
                : null,
            value: app.reminderOn,
            onChanged: (on) => _toggleReminder(context, app, on),
          ),
          if (app.reminderOn)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                icon: const Icon(Icons.schedule),
                label: Text(context.d(TimeOfDay(hour: app.reminderHour, minute: app.reminderMinute).format(context))),
                onPressed: () async {
                  final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: app.reminderHour, minute: app.reminderMinute));
                  if (t == null || !context.mounted) return;
                  _toggleReminder(context, app, true, time: t);
                },
              ),
            ),
          SectionTitle(context.t('about')),
          Text(context.t('about_body'), style: const TextStyle(height: 1.75)),
          const SizedBox(height: 10),
          NoteBox(context.t('disclaimer'), icon: Icons.info_outline),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.account_balance_outlined),
            title: Text(context.t('official')),
            subtitle: const Text('etec.gov.sa', textDirection: TextDirection.ltr),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => openLink(officialUrl),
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
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.delete_sweep_outlined),
            title: Text(context.t('reset')),
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  content: Text(tx(app.lang, 'reset_confirm')),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tx(app.lang, 'cancel'))),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tx(app.lang, 'ok'))),
                  ],
                ),
              );
              if (ok == true) app.resetProgress();
            },
          ),
          const SizedBox(height: 8),
          Center(child: Text(context.t('version', {'v': appVersion}), style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}
