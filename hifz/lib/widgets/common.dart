import 'dart:math' as math;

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

/// Opens a list of the numbers [from]..[to], with [value] in sight, and gives the one he touches.
Future<int?> pickFrom(BuildContext context, {required int value, required int from, required int to, required String Function(int i) label}) => showDialog<int>(
      context: context,
      builder: (_) => Dialog(clipBehavior: Clip.antiAlias, insetPadding: const EdgeInsets.all(28), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420, maxHeight: 460), child: _Choices(value: value, from: from, to: to, label: label))),
    );

class _Choices extends StatefulWidget {
  const _Choices({required this.value, required this.from, required this.to, required this.label});
  final int value, from, to;
  final String Function(int i) label;
  @override
  State<_Choices> createState() => _ChoicesState();
}

class _ChoicesState extends State<_Choices> {
  ScrollController? _at;

  @override
  void dispose() {
    _at?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context), row = math.max(52.0, MediaQuery.textScalerOf(context).scale(40)), n = widget.to - widget.from + 1;
    _at ??= ScrollController(initialScrollOffset: math.max(0, (widget.value - widget.from - 3) * row));
    return ListView.builder(
      controller: _at,
      shrinkWrap: n < 9,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemExtent: row,
      itemCount: n,
      itemBuilder: (c, i) {
        final v = widget.from + i, on = v == widget.value;
        return InkWell(
          key: Key('pick-$v'),
          onTap: () => Navigator.of(c).pop(v),
          child: Container(
            color: on ? t.colorScheme.primaryContainer : null,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            alignment: AlignmentDirectional.centerStart,
            child: Text(widget.label(v), maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.titleMedium?.copyWith(color: on ? t.colorScheme.onPrimaryContainer : null)),
          ),
        );
      },
    );
  }
}

/// A field that shows one of many choices. The ordinary one builds all of them each time it is drawn, this one only those on the screen.
class PickField extends StatelessWidget {
  const PickField({super.key, required this.title, required this.value, required this.from, required this.to, required this.label, required this.onPicked});
  final String title;
  final int value, from, to;
  final String Function(int i) label;
  final ValueChanged<int> onPicked;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: t.textTheme.bodySmall),
      const SizedBox(height: 4),
      Semantics(
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () async {
            final v = await pickFrom(context, value: value, from: from, to: to, label: label);
            if (v != null && context.mounted) onPicked(v);
          },
          child: InputDecorator(
            decoration: const InputDecoration(suffixIcon: Icon(Icons.arrow_drop_down_rounded)),
            child: Text(label(value), maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.titleMedium),
          ),
        ),
      ),
    ]);
  }
}
