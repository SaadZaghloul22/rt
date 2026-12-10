import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/links.dart';
import '../data/names.dart';
import '../l10n/strings.dart';
import '../main.dart';
import '../services/reminder.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'names_screen.dart';

const sources = {
  'src_bukhari': 'https://sunnah.com/bukhari:2736',
  'src_tirmidhi': 'https://sunnah.com/tirmidhi:3507',
};

const langNames = {'ar': 'العربية', 'en': 'English', 'ur': 'اردو', 'id': 'Indonesia', 'tr': 'Türkçe', 'fr': 'Français'};

/// Opens an email to the developer.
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

/// Schedules (or re-schedules) the daily name in the current language.
Future<void> armReminder(AppState app, {bool ask = false}) async {
  ({String title, String body}) content(DateTime day) {
    final x = app.names[nameOfDayIndex(day)];
    final title = tx(app.lang, 'rem_title', {'name': app.lang == 'ar' ? x.plain : '${x.plain} · ${x.lat}'});
    return (title: title, body: '${x.meaning(app.lang)} — ${x.note(app.lang)}');
  }

  final channel = tx(app.lang, 'rem_channel');
  if (ask) {
    final ok = await Reminder.enable(app.remHour, app.remMinute, content, channel);
    app.setReminder(on: ok);
    messengerKey.currentState?.showSnackBar(SnackBar(content: Text(tx(app.lang, ok ? 'rem_on' : 'rem_denied'))));
  } else {
    await Reminder.schedule(app.remHour, app.remMinute, content, channel);
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final time = TimeOfDay(hour: app.remHour, minute: app.remMinute);

    Widget seg<T>(Key key, Map<T, String> items, T value, ValueChanged<T> onChanged) => SizedBox(
          width: double.infinity,
          child: SegmentedButton<T>(
            key: key,
            showSelectedIcon: false,
            segments: [for (final e in items.entries) ButtonSegment(value: e.key, label: Text(e.value, textAlign: TextAlign.center))],
            selected: {value},
            onSelectionChanged: (s) => onChanged(s.first),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(context.t('settings'))),
      body: ListView(
        key: const Key('settings-list'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionTitle(context.t('language')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in langNames.entries)
              ChoiceChip(
                key: Key('lang-${e.key}'),
                label: Text(e.value),
                selected: app.lang == e.key,
                onSelected: (_) {
                  app.setLang(e.key);
                  if (app.reminderOn) armReminder(app).catchError((_) {});
                },
              ),
          ]),
          SectionTitle(context.t('rem_section')),
          Card(
            child: Column(children: [
              SwitchListTile(
                key: const Key('rem-switch'),
                title: Text(context.t('rem_switch')),
                subtitle: Text(context.t('rem_sub')),
                value: app.reminderOn,
                onChanged: (on) async {
                  if (on) {
                    try {
                      await armReminder(app, ask: true);
                    } catch (_) {
                      app.setReminder(on: false);
                    }
                  } else {
                    app.setReminder(on: false);
                    await Reminder.disable().catchError((_) {});
                  }
                },
              ),
              ListTile(
                key: const Key('rem-time'),
                leading: const Icon(Icons.schedule),
                title: Text(context.t('rem_time')),
                trailing: Text(time.format(context), style: const TextStyle(fontWeight: FontWeight.w800)),
                onTap: () async {
                  final t = await showTimePicker(context: context, initialTime: time);
                  if (t == null) return;
                  app.setReminder(on: app.reminderOn, hour: t.hour, minute: t.minute);
                  if (app.reminderOn) await armReminder(app).catchError((_) {});
                },
              ),
            ]),
          ),
          SectionTitle(context.t('theme')),
          seg(const Key('theme-switch'), {0: context.t('theme_system'), 1: context.t('theme_light'), 2: context.t('theme_dark')}, app.themeMode, app.setTheme),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.restart_alt),
            title: Text(context.t('reset')),
            enabled: app.learned.isNotEmpty,
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  content: Text(ctx.t('reset_q')),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('cancel'))),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.t('clear'))),
                  ],
                ),
              );
              if (ok == true) app.clearLearned();
            },
          ),
          SectionTitle(context.t('about')),
          Text(context.t('about_body'), style: const TextStyle(height: 1.75)),
          const SizedBox(height: 6),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: Text(context.t('about_list')),
            onTap: () => showAboutList(context),
          ),
          SectionTitle(context.t('sources')),
          for (final e in sources.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(context.t(e.key)),
              subtitle: Text(Uri.parse(e.value).host, textDirection: TextDirection.ltr),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => openLink(e.value),
            ),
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
