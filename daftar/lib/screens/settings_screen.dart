import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../core/links.dart';
import '../data/countries.dart';
import '../l10n/strings.dart';
import '../services/alerts.dart';
import '../services/backup.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../state/ledger.dart';
import '../widgets/ask_sheet.dart';
import '../widgets/common.dart';
import '../widgets/currencies.dart';
import 'lock_screen.dart';
import '../ads/ads.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<String?> _text(BuildContext context, {required String title, required String value, String? help, int lines = 1, String? reset}) {
    final c = TextEditingController(text: value);
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              key: const Key('settings-text'),
              controller: c,
              autofocus: true,
              minLines: lines,
              maxLines: lines == 1 ? 1 : lines + 3,
              maxLength: lines == 1 ? 50 : 400,
            ),
            if (help != null) Text(help, style: TextStyle(fontSize: 12.5, color: Theme.of(d).hintColor, height: 1.5)),
          ]),
        ),
        actions: [
          if (reset != null) TextButton(onPressed: () => c.text = reset, child: Text(d.t('template_reset'))),
          TextButton(onPressed: () => Navigator.pop(d), child: Text(d.t('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
            onPressed: () => Navigator.pop(d, c.text),
            child: Text(d.t('save')),
          ),
        ],
      ),
    );
  }

  Future<void> _country(BuildContext context) async {
    final app = context.read<AppState>();
    final db = context.read<Ledger>().db;
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .75,
        builder: (_, scroll) => ListView(
          controller: scroll,
          children: [
            for (final k in countries)
              ListTile(
                key: Key('country-${k.code}'),
                title: Text(k.name(app.lang)),
                subtitle: Text('${k.currency}${k.dial.isEmpty ? '' : '  •  +${k.dial}'}'),
                trailing: k.code == app.country.code ? Icon(Icons.check_rounded, color: Theme.of(c).colorScheme.primary) : null,
                onTap: () => Navigator.pop(c, k.code),
              ),
          ],
        ),
      ),
    );
    if (code == null) return;
    // Amounts already recorded in that currency as an extra one would look like the shop's own.
    final currency = countryByCode(code).currency;
    if (currency != app.country.currency && (await db.usedCurrencies()).contains(currency)) {
      toast(tx(app.lang, 'currency_in_use', {'c': currency}), duration: const Duration(seconds: 6));
      return;
    }
    await app.setCountry(code);
  }

  Future<void> _pin(BuildContext context, bool on) async {
    final app = context.read<AppState>();
    if (on) {
      final pin = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const LockScreen(mode: PinMode.create)));
      if (pin == null) return;
      await app.setPin(pin);
      toast(tx(app.lang, 'pin_on'));
    } else {
      final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const LockScreen(mode: PinMode.verify)));
      if (ok != true) return;
      await app.setPin(null);
      toast(tx(app.lang, 'pin_off'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final hint = Theme.of(context).hintColor;
    final age = app.lastBackup;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('settings'))),
      body: ListView(
        key: const Key('settings-list'),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          ListTile(
            key: const Key('shop'),
            leading: const Icon(Icons.storefront_rounded),
            title: Text(context.t('shop_name')),
            subtitle: Text(app.shop.isEmpty ? context.t('shop_empty') : app.shop),
            onTap: () async {
              final v = await _text(context, title: context.tr('shop_name'), value: app.shop, help: context.tr('shop_help'));
              if (v != null) await app.setShop(v);
            },
          ),
          ListTile(
            key: const Key('shop-info'),
            leading: const Icon(Icons.receipt_long_rounded),
            title: Text(context.t('shop_info')),
            subtitle: Text(app.shopInfo.isEmpty ? context.t('shop_info_help') : app.shopInfo),
            onTap: () async {
              final v = await _text(context, title: context.tr('shop_info'), value: app.shopInfo, help: context.tr('shop_info_help'), lines: 2);
              if (v != null) await app.setShopInfo(v);
            },
          ),
          ListTile(
            key: const Key('country'),
            leading: const Icon(Icons.public_rounded),
            title: Text(context.t('country')),
            subtitle: Text('${app.country.name(app.lang)} • ${app.country.currency}'),
            onTap: () => _country(context),
          ),
          ListTile(
            key: const Key('currencies'),
            leading: const Icon(Icons.currency_exchange_rounded),
            title: Text(context.t('extra_currencies')),
            subtitle: Text(app.extras.isEmpty ? context.t('extra_currencies_help') : app.extras.map(app.symbolOf).join('  •  ')),
            onTap: () => showCurrencies(context),
          ),
          SectionTitle(context.t('language')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<String>(
              key: const Key('lang'),
              segments: [for (final l in appLangs) ButtonSegment(value: l, label: Text(langNames[l]!))],
              selected: {app.lang},
              showSelectedIcon: false,
              onSelectionChanged: (s) => app.setLang(s.first),
            ),
          ),
          SectionTitle(context.t('theme')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(context.t('theme_system'))),
                ButtonSegment(value: 1, label: Text(context.t('theme_light'))),
                ButtonSegment(value: 2, label: Text(context.t('theme_dark'))),
              ],
              selected: {app.themeMode},
              showSelectedIcon: false,
              onSelectionChanged: (s) => app.setTheme(s.first),
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            key: const Key('template'),
            leading: const Icon(Icons.chat_outlined),
            title: Text(context.t('template')),
            subtitle: Text(
              (app.template.isEmpty ? context.t('msg_default') : app.template)
                  .replaceAll('{name}', '«${context.t('customer_name')}»')
                  .replaceAll('{amount}', money(125 * unit, symbol: app.symbol, lang: app.lang, decimals: app.decimals))
                  .replaceAll('{shop}', app.shop.isEmpty ? context.t('msg_shop_fallback') : app.shop)
                  .replaceAll('\n', ' '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () async {
              final def = context.tr('msg_default');
              final v = await _text(
                context,
                title: context.tr('template'),
                value: app.template.isEmpty ? def : app.template,
                help: context.tr('template_help'),
                lines: 4,
                reset: def,
              );
              if (v != null) await app.setTemplate(v.trim() == def ? '' : v);
            },
          ),
          SwitchListTile(
            key: const Key('alerts'),
            secondary: const Icon(Icons.notifications_active_outlined),
            title: Text(context.t('al')),
            subtitle: Text(context.t('al_help')),
            value: app.alerts ?? false,
            onChanged: (v) async {
              if (!v) return app.setAlerts(false);
              if (!await allowAlerts(app)) toast(tx(app.lang, 'al_off'), duration: const Duration(seconds: 6));
            },
          ),
          if (app.alerts ?? false)
            ListTile(
              key: const Key('alert-time'),
              leading: const Icon(Icons.schedule_rounded),
              title: Text(context.t('al_time')),
              trailing: Text(TimeOfDay(hour: app.alertAt ~/ 60, minute: app.alertAt % 60).format(context), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              onTap: () async {
                final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: app.alertAt ~/ 60, minute: app.alertAt % 60));
                if (t != null) await app.setAlertAt(t.hour * 60 + t.minute);
              },
            ),
          SwitchListTile(
            key: const Key('pin'),
            secondary: const Icon(Icons.lock_outline_rounded),
            title: Text(context.t('pin')),
            subtitle: Text(context.t('pin_help')),
            value: app.pinOn,
            onChanged: (v) => _pin(context, v),
          ),
          SectionTitle(context.t('backup')),
          ListTile(
            key: const Key('backup-now'),
            leading: const Icon(Icons.cloud_upload_outlined),
            title: Text(context.t('backup_now')),
            subtitle: Text(
              '${context.t('backup_help')}\n${age == null ? context.t('backup_never') : context.t('backup_last', {'d': dateText(age, app.lang)})}',
            ),
            isThreeLine: true,
            onTap: () => Backup.export(context),
          ),
          ListTile(
            key: const Key('restore'),
            leading: const Icon(Icons.settings_backup_restore_rounded),
            title: Text(context.t('restore')),
            subtitle: Text(context.t('restore_help')),
            onTap: () => Backup.restore(context),
          ),
          SectionTitle(context.t('about')),
          ListTile(
            leading: const Icon(Icons.star_outline_rounded),
            title: Text(context.t('rate')),
            onTap: () async {
              if (!await StorePrompts.openStore()) await openExternal(Uri.parse(storeUrl));
            },
          ),
          ListTile(
            leading: const Icon(Icons.share_outlined),
            title: Text(context.t('share_app')),
            onTap: () => SharePlus.instance.share(ShareParams(text: context.tr('share_app_text', {'url': storeUrl}))),
          ),
          const AdsPrivacyTile(),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(context.t('privacy')),
            subtitle: Text(context.t('privacy_note')),
            onTap: () => openExternal(Uri.parse(privacyUrl)),
          ),
          ListTile(
            key: const Key('ask'),
            leading: const Icon(Icons.lightbulb_outline_rounded),
            title: Text(context.t('ask_title')),
            subtitle: Text(context.t('ask_body')),
            onTap: () => showAskSheet(context),
          ),
          ListTile(
            leading: const Icon(Icons.mail_outline_rounded),
            title: Text(context.t('contact')),
            subtitle: const Text(developerEmail),
            onTap: () => openExternal(Uri(scheme: 'mailto', path: developerEmail, query: 'subject=${Uri.encodeComponent(context.tr('app'))}')),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(context.t('version', {'v': appVersion}), textAlign: TextAlign.center, style: TextStyle(color: hint, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}
