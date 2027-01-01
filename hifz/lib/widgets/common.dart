import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/links.dart';
import '../l10n/strings.dart';
import '../services/reminder.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../state/memory.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();

void say(String text) => messengerKey.currentState
  ?..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

Future<bool> openLink(String url) async {
  final uri = Uri.parse(url);
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication) || await launchUrl(uri);
  } catch (e) {
    debugPrint('link: $e');
    return false;
  }
}

Future<void> rateApp() async {
  if (!await StorePrompts.openStore()) await openLink(storeUrl);
}

Future<void> writeToUs(String lang) async {
  final uri = Uri(scheme: 'mailto', path: developerEmail, query: 'subject=${Uri.encodeComponent('${tx(lang, 'app')} $appVersion')}');
  var ok = false;
  try {
    ok = await launchUrl(uri);
  } catch (_) {}
  if (!ok) say('${tx(lang, 'no_mail')} $developerEmail');
}

/// Schedules the daily reminder for the next days, each with the number of verses due by then.
Future<void> armReminder(AppState app, {bool ask = false}) async {
  final lang = app.lang;
  ({String title, String body}) content(DateTime day) {
    final n = app.memory.dueCount(dayOf(day));
    return (title: tx(lang, 'rem_title'), body: n == 0 ? tx(lang, 'rem_body0') : tx(lang, 'rem_body', {'n': versesText(lang, n)}));
  }

  if (!ask) return Reminder.schedule(app.remHour, app.remMinute, content, tx(lang, 'rem_channel'));
  var ok = false;
  try {
    ok = await Reminder.enable(app.remHour, app.remMinute, content, tx(lang, 'rem_channel'));
  } catch (e) {
    debugPrint('reminder: $e');
  }
  app.setReminder(on: ok);
  say(tx(lang, ok ? 'rem_on' : 'rem_denied'));
}

/// Keeps text readable on tablets.
class Measure extends StatelessWidget {
  const Measure({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680), child: child));
}

class EmptyNote extends StatelessWidget {
  const EmptyNote({super.key, required this.icon, required this.title, required this.body, this.below});
  final IconData icon;
  final String title, body;
  final Widget? below;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 28, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 34, color: t.colorScheme.primary),
        const SizedBox(height: 12),
        Text(title, style: t.textTheme.titleLarge),
        const SizedBox(height: 6),
        Text(body, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        if (below != null) ...[const SizedBox(height: 14), below!],
      ]),
    );
  }
}

/// The buttons at the foot of a screen.
class Foot extends StatelessWidget {
  const Foot({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(color: s.surface, border: Border(top: BorderSide(color: s.outlineVariant))),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Measure(child: child),
    );
  }
}

/// Should the phone tell him when he slips? One tap goes to the next of the three answers.
class AlertButton extends StatelessWidget {
  const AlertButton({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final name = context.t('alert_is', {'v': tx(app.lang, 'alert${app.alert}')});
    return IconButton(
      key: const Key('alert'),
      tooltip: name,
      icon: Icon(const [Icons.notifications_off_outlined, Icons.vibration_rounded, Icons.notifications_active_outlined][app.alert]),
      onPressed: () {
        app.setAlert((app.alert + 2) % 3); // with sound, only a shake, nothing
        app.slipped(); // so he knows what it is like
        say(tx(app.lang, 'alert_is', {'v': tx(app.lang, 'alert${app.alert}')}));
      },
    );
  }
}

/// A thin line that fills from the start.
class Fill extends StatelessWidget {
  const Fill(this.part, {super.key, this.height = 6, this.strong = false});
  final double part, height;
  final bool strong; // the empty part must be seen too
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(value: part.clamp(0, 1), minHeight: height, backgroundColor: strong ? s.outlineVariant : s.surfaceContainer, color: s.primary),
    );
  }
}
