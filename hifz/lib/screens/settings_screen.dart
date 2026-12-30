import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/links.dart';
import '../core/theme.dart';
import '../l10n/strings.dart';
import '../services/reminder.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _deleteFile(BuildContext context, AppState app) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tx(app.lang, 'file_del_q')),
        content: Text(tx(app.lang, 'file_del_b')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tx(app.lang, 'cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tx(app.lang, 'file_del'))),
        ],
      ),
    );
    if (yes != true) return;
    await app.ear.close();
    await app.model.remove();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), t = Theme.of(context);
    Widget title(String key) => Padding(padding: const EdgeInsets.fromLTRB(4, 22, 4, 8), child: Text(context.t(key), style: t.textTheme.titleMedium));
    Widget card(List<Widget> rows) => Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: [for (final (i, r) in rows.indexed) ...[if (i > 0) const Divider(indent: 16, endIndent: 16), r]]),
        );
    ListTile row(IconData icon, String key, VoidCallback onTap) =>
        ListTile(leading: Icon(icon), title: Text(context.t(key), style: t.textTheme.bodyLarge), onTap: onTap);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('settings'))),
      body: SafeArea(
        child: Measure(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 28), children: [
            title('language'),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [ButtonSegment(value: 'ar', label: Text('العربية')), ButtonSegment(value: 'en', label: Text('English'))],
              selected: {app.lang},
              onSelectionChanged: (v) {
                app.setLang(v.first);
                if (app.reminderOn) armReminder(app).catchError((_) {});
              },
            ),
            title('theme'),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [for (final (i, k) in ['theme_system', 'theme_light', 'theme_dark'].indexed) ButtonSegment(value: i, label: Text(context.t(k)))],
              selected: {app.themeMode},
              onSelectionChanged: (v) => app.setTheme(v.first),
            ),
            title('text_size'),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Column(children: [
                  Text('ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ', textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont, fontSize: app.size, height: 2, color: t.colorScheme.onSurface)),
                  Slider(value: app.size, min: 22, max: 40, divisions: 9, label: '${app.size.round()}', onChanged: app.setSize),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            card([
              SwitchListTile(title: Text(context.t('hide'), style: t.textTheme.bodyLarge), value: app.hide, onChanged: app.setHide),
              SwitchListTile(
                key: const Key('reminder'),
                title: Text(context.t('rem_switch'), style: t.textTheme.bodyLarge),
                value: app.reminderOn,
                onChanged: (v) {
                  if (v) {
                    armReminder(app, ask: true);
                  } else {
                    app.setReminder(on: false);
                    Reminder.disable().catchError((_) {});
                  }
                },
              ),
              if (app.reminderOn)
                ListTile(
                  title: Text(context.t('rem_time'), style: t.textTheme.bodyLarge),
                  trailing: Text(TimeOfDay(hour: app.remHour, minute: app.remMinute).format(context), style: t.textTheme.titleMedium),
                  onTap: () async {
                    final v = await showTimePicker(context: context, initialTime: TimeOfDay(hour: app.remHour, minute: app.remMinute));
                    if (v == null) return;
                    app.setReminder(on: true, hour: v.hour, minute: v.minute);
                    armReminder(app).catchError((_) {});
                  },
                ),
              ListenableBuilder(
                listenable: app.model,
                builder: (context, _) => ListTile(
                  title: Text(context.t('file_row'), style: t.textTheme.bodyLarge),
                  subtitle: Text(app.model.ready ? context.t('file_have', {'mb': (app.model.total / 1048576).round()}) : context.t('file_not')),
                  trailing: app.model.ready ? TextButton(onPressed: () => _deleteFile(context, app), child: Text(context.t('file_del'))) : null,
                ),
              ),
            ]),
            title('about'),
            Text(context.t('limits'), style: t.textTheme.bodyMedium),
            const SizedBox(height: 8),
            Text(context.t('voice_note'), style: t.textTheme.bodyMedium),
            const SizedBox(height: 14),
            card([
              row(Icons.star_outline_rounded, 'rate', rateApp),
              row(Icons.share_outlined, 'share', () => SharePlus.instance.share(ShareParams(text: tx(app.lang, 'share_text', {'url': storeUrl})))),
              row(Icons.mail_outline_rounded, 'contact', () => writeToUs(app.lang)),
              row(Icons.privacy_tip_outlined, 'privacy', () => openLink(privacyUrl)),
            ]),
            title('sources'),
            Text(context.t('sources_body'), style: t.textTheme.bodySmall),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(onPressed: () => showLicensePage(context: context, applicationName: tx(app.lang, 'app'), applicationVersion: appVersion), child: Text(context.t('licenses'))),
            ),
            Text(context.t('version', {'v': appVersion}), style: t.textTheme.bodySmall),
          ]),
        ),
      ),
    );
  }
}
