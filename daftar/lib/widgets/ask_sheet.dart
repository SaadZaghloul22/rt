import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/links.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import 'common.dart';

/// What owners can ask for with one tap.
const askTopics = ['ask_pdf', 'ask_items', 'ask_suppliers', 'ask_alerts', 'ask_sync'];

/// The message an owner sends us. It goes through their own email app; the app itself sends nothing.
String askText(AppState app, Set<String> topics, String details) => [
      tx(app.lang, 'ask_intro'),
      for (final k in askTopics)
        if (topics.contains(k)) '• ${tx(app.lang, k)}',
      if (details.trim().isNotEmpty) details.trim(),
      '',
      '$appVersion • ${app.country.code} • ${app.lang}',
    ].join('\n');

Uri askMail(String subject, String body) => Uri(
      scheme: 'mailto',
      path: developerEmail,
      query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
    );

/// Asks what is missing from the app. Returns true once the owner's email app was opened.
Future<bool> showAskSheet(BuildContext context) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const AskSheet(),
    ) ??
    false;

class AskSheet extends StatefulWidget {
  const AskSheet({super.key});

  @override
  State<AskSheet> createState() => AskSheetState();
}

class AskSheetState extends State<AskSheet> {
  final details = TextEditingController();
  final topics = <String>{};
  bool empty = false;

  @override
  void dispose() {
    details.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (topics.isEmpty && details.text.trim().isEmpty) {
      setState(() => empty = true);
      return;
    }
    final app = context.read<AppState>();
    final nav = Navigator.of(context);
    final body = askText(app, topics, details.text);
    if (!await openExternal(askMail(tx(app.lang, 'ask_subject'), body))) {
      await Clipboard.setData(ClipboardData(text: body));
      toast(tx(app.lang, 'ask_copied', {'e': developerEmail}), duration: const Duration(seconds: 8));
    }
    nav.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(context.t('ask_title'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(context.t('ask_body'), style: TextStyle(fontSize: 13.5, color: hint, height: 1.5)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final k in askTopics)
              FilterChip(
                key: Key(k),
                label: Text(context.t(k)),
                selected: topics.contains(k),
                onSelected: (v) => setState(() {
                  v ? topics.add(k) : topics.remove(k);
                  empty = false;
                }),
              ),
          ]),
          const SizedBox(height: 12),
          TextField(
            key: const Key('ask-details'),
            controller: details,
            minLines: 2,
            maxLines: 4,
            maxLength: 400,
            onChanged: (_) {
              if (empty) setState(() => empty = false);
            },
            decoration: InputDecoration(
              labelText: context.t('ask_details'),
              alignLabelWithHint: true,
              counterText: '',
              errorText: empty ? context.t('ask_pick') : null,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            key: const Key('ask-send'),
            onPressed: send,
            icon: const Icon(Icons.mail_outline_rounded),
            label: Text(context.t('ask_send')),
          ),
          const SizedBox(height: 8),
          Text(context.t('ask_note'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: hint, height: 1.5)),
        ]),
      ),
    );
  }
}
