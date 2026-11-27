import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../services/ai_service.dart';
import '../services/career_ai.dart';

/// Runs an AI call, turning failures into a short message. Returns null on failure.
Future<T?> runAi<T>(BuildContext context, Future<T> Function(CareerAi ai) job) async {
  final ai = context.read<CareerAi>();
  final messenger = ScaffoldMessenger.of(context);
  final busy = context.tr('ai_busy'), offline = context.tr('ai_offline'), failed = context.tr('ai_failed');
  try {
    return await job(ai);
  } on AiException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.offline ? offline : (e.busy ? busy : failed))));
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(failed)));
  }
  return null;
}

Future<void> openLink(String url) async {
  final uri = Uri.parse(url);
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    await launchUrl(uri);
  }
}

Future<void> reportAi(BuildContext context, String content) async {
  final subject = context.tr('report_subject');
  final done = context.tr('report_done');
  final messenger = ScaffoldMessenger.of(context);
  final body = '---\n${content.length > 1500 ? content.substring(0, 1500) : content}\n---\n';
  final uri = Uri(
    scheme: 'mailto',
    path: developerEmail,
    query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
  );
  try {
    await launchUrl(uri);
  } catch (_) {}
  messenger.showSnackBar(SnackBar(content: Text(done)));
}

void copyText(BuildContext context, String text) {
  Clipboard.setData(ClipboardData(text: text));
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('copied')), duration: const Duration(seconds: 1)));
}

/// The coral "AI" action button with its own loading state.
class AiButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onPressed;
  final bool compact;
  const AiButton({super.key, required this.label, required this.loading, required this.onPressed, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      backgroundColor: AppColors.teal,
      foregroundColor: Colors.white,
      disabledBackgroundColor: AppColors.teal.withValues(alpha: .55),
      disabledForegroundColor: Colors.white,
      padding: compact ? const EdgeInsets.symmetric(horizontal: 14, vertical: 6) : const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      textStyle: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: compact ? 13 : 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      visualDensity: compact ? VisualDensity.compact : null,
    );
    return FilledButton.icon(
      style: style,
      onPressed: loading ? null : onPressed,
      icon: loading
          ? SizedBox(width: compact ? 14 : 18, height: compact ? 14 : 18, child: const CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
          : Icon(Icons.auto_awesome, size: compact ? 16 : 20),
      label: Text(loading ? context.t('thinking') : label),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Row(children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
          ?trailing,
        ]),
      );
}

/// A block of AI output with copy, share and report actions and the AI notice.
class AiOutput extends StatelessWidget {
  final String text;
  final Widget? child;
  final List<Widget> actions;
  const AiOutput({super.key, required this.text, this.child, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          child ?? SelectableText(text, style: const TextStyle(fontSize: 15, height: 1.7)),
          const SizedBox(height: 8),
          Row(children: [
            Icon(Icons.auto_awesome, size: 14, color: scheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Expanded(child: Text(context.t('ai_note'), style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant))),
          ]),
          Wrap(alignment: WrapAlignment.end, children: [
            ...actions,
            TextButton.icon(onPressed: () => copyText(context, text), icon: const Icon(Icons.copy, size: 18), label: Text(context.t('copy'))),
            TextButton.icon(
                onPressed: () => SharePlus.instance.share(ShareParams(text: text)),
                icon: const Icon(Icons.share, size: 18),
                label: Text(context.t('share'))),
            TextButton.icon(
                onPressed: () => reportAi(context, text),
                icon: const Icon(Icons.flag_outlined, size: 18),
                label: Text(context.t('report'))),
          ]),
        ]),
      ),
    );
  }
}

/// Chip-like button that opens a job site search.
class SiteButton extends StatelessWidget {
  final String name;
  final VoidCallback onTap;
  const SiteButton({super.key, required this.name, required this.onTap});
  @override
  Widget build(BuildContext context) => ActionChip(
        avatar: const Icon(Icons.open_in_new, size: 16),
        label: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
        onPressed: onTap,
      );
}

class EmptyHint extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const EmptyHint({super.key, required this.icon, required this.text, this.action});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary.withValues(alpha: .5)),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.6)),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ]),
      );
}
