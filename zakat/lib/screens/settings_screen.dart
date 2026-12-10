import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/links.dart';
import '../engine/zakat.dart';
import '../l10n/strings.dart';
import '../main.dart';
import '../services/reminder.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

/// Where the rules and the prices come from.
const sources = {
  'src_quran': 'https://quran.com/9/60',
  'src_nisab': 'https://sunnah.com/abudawud:1573',
  'src_fitr': 'https://sunnah.com/bukhari:1503',
  'src_gold': 'https://gold-api.com',
  'src_fx': 'https://www.exchangerate-api.com',
};

const langNames = {'ar': 'العربية', 'en': 'English', 'ur': 'اردو', 'id': 'Indonesia', 'tr': 'Türkçe', 'fr': 'Français'};

/// Opens an email to the developer about a problem.
Future<void> reportProblem(BuildContext context, String details) async {
  final lang = context.read<AppState>().lang;
  final subject = tx(lang, 'report_subject');
  final uri = Uri(
    scheme: 'mailto',
    path: developerEmail,
    query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent('$details\n\n')}',
  );
  var ok = false;
  try {
    ok = await launchUrl(uri);
  } catch (_) {}
  if (!ok) {
    messengerKey.currentState?.showSnackBar(SnackBar(content: Text('${tx(lang, 'no_mail')} $developerEmail')));
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _toggleReminder(BuildContext context, bool on) async {
    final app = context.read<AppState>();
    final lang = app.lang;
    if (!on) {
      app.setReminder(on: false);
      await Reminder.disable().catchError((_) {});
      return;
    }
    var ok = false;
    try {
      ok = await Reminder.enable(
        month: app.remMonth,
        day: app.remDay,
        title: tx(lang, 'rem_title'),
        body: tx(lang, 'rem_body'),
        channel: tx(lang, 'rem_channel'),
      );
    } catch (_) {}
    app.setReminder(on: ok);
    messengerKey.currentState?.showSnackBar(SnackBar(content: Text(tx(lang, ok ? 'rem_on' : 'rem_denied'))));
  }

  Future<void> _setDate(BuildContext context, {int? month, int? day}) async {
    final app = context.read<AppState>();
    app.setReminder(on: app.reminderOn, month: month, day: day);
    if (!app.reminderOn) return;
    try {
      await Reminder.schedule(
        month: app.remMonth,
        day: app.remDay,
        title: tx(app.lang, 'rem_title'),
        body: tx(app.lang, 'rem_body'),
        channel: tx(app.lang, 'rem_channel'),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.country;
    final months = context.t('h_months').split(',');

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
                onSelected: (_) => app.setLang(e.key),
              ),
          ]),
          SectionTitle(context.t('country')),
          Card(
            child: ListTile(
              key: const Key('settings-country'),
              leading: Text(c.flag, style: const TextStyle(fontSize: 26)),
              title: Text(c.name(app.lang)),
              subtitle: Text(context.t('currency_is', {'c': c.currency})),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => pickCountry(context),
            ),
          ),
          SectionTitle(context.t('nisab_basis')),
          seg(const Key('basis-switch'), {NisabBasis.gold: context.t('basis_gold'), NisabBasis.silver: context.t('basis_silver')}, app.basis, app.setBasis),
          const SizedBox(height: 8),
          NoteBox(context.t('basis_note')),
          SectionTitle(context.t('jewelry_title')),
          seg(const Key('jewelry-switch'), {true: context.t('jewelry_yes'), false: context.t('jewelry_no')}, app.jewelry, app.setJewelry),
          const SizedBox(height: 8),
          NoteBox(context.t('jewelry_note')),
          SectionTitle(context.t('year_title')),
          seg(const Key('year-switch'), {YearType.lunar: context.t('year_lunar'), YearType.solar: context.t('year_solar')}, app.year, app.setYear),
          const SizedBox(height: 8),
          NoteBox(context.t('year_note')),
          SectionTitle(context.t('rem_section')),
          Card(
            child: Column(children: [
              SwitchListTile(
                key: const Key('rem-switch'),
                title: Text(context.t('rem_switch')),
                subtitle: Text(context.t('rem_sub')),
                value: app.reminderOn,
                onChanged: (v) => _toggleReminder(context, v),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Row(children: [
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<int>(
                      key: const Key('rem-day'),
                      initialValue: app.remDay,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: context.t('day'), isDense: true),
                      items: [for (var d = 1; d <= 30; d++) DropdownMenuItem(value: d, child: Text('$d'))],
                      onChanged: (v) => _setDate(context, day: v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<int>(
                      key: const Key('rem-month'),
                      initialValue: app.remMonth,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: context.t('month'), isDense: true),
                      items: [for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text(months.length == 12 ? months[m - 1] : '$m', overflow: TextOverflow.ellipsis))],
                      onChanged: (v) => _setDate(context, month: v),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
          SectionTitle(context.t('theme')),
          seg(const Key('theme-switch'), {0: context.t('theme_system'), 1: context.t('theme_light'), 2: context.t('theme_dark')}, app.themeMode, app.setTheme),
          SectionTitle(context.t('about')),
          Text(context.t('about_body'), style: const TextStyle(height: 1.75)),
          const SizedBox(height: 10),
          NoteBox(context.t('disclaimer'), icon: Icons.gavel_outlined),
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
            onTap: () => reportProblem(context, '${c.code} · ${c.currency} · ${app.lang} · v$appVersion'),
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
