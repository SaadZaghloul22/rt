import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/styles.dart';
import '../core/theme.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
          ?trailing,
        ]),
      );
}

class NoteBox extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color? color;
  const NoteBox(this.text, {super.key, this.icon = Icons.info_outline, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.withValues(alpha: .08), borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: c),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, height: 1.6))),
      ]),
    );
  }
}

/// The Prophetic manners after a dream; [good] picks the pleasant-dream version.

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyState({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(children: [
          Icon(icon, size: 48, color: AppColors.gold),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(height: 1.7)),
        ]),
      );
}

/// Placeholder rows while the books load.

/// Placeholder rows while the books load.
class SkeletonList extends StatelessWidget {
  final int count;
  const SkeletonList({super.key, this.count = 5});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.surfaceContainerHigh;
    return Column(children: [
      for (var i = 0; i < count; i++)
        Container(
          height: 74,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(18)),
        ),
    ]);
  }
}


/// Copies [text], tells the user, and may ask for a review after a few copies.
Future<void> copyStyled(BuildContext context, String text) async {
  final app = context.read<AppState>();
  final messenger = ScaffoldMessenger.of(context);
  final msg = context.tr('copied');
  await Clipboard.setData(ClipboardData(text: text));
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  if (app.countCopy() >= 5) StorePrompts.maybeAskReview();
}

/// Paragraph direction from the first letter (Arabic → RTL, Latin → LTR), like most apps paste it.
TextDirection directionOf(String text) {
  for (final r in text.runes) {
    if ((r >= 0x0600 && r <= 0x06FF) || (r >= 0x0750 && r <= 0x077F) || (r >= 0xFB50 && r <= 0xFEFF)) return TextDirection.rtl;
    if ((r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A) || (r >= 0x1D400 && r <= 0x1D7FF)) return TextDirection.ltr;
  }
  return TextDirection.rtl;
}

/// One decorated result with copy, save and share.
class StyleTile extends StatelessWidget {
  final String text;
  const StyleTile(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final saved = app.isFavorite(text);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => copyStyled(context, text),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 4, 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(text, textDirection: directionOf(text), style: const TextStyle(fontSize: 21, height: 1.5)),
                Text(context.t('chars', {'n': '${Zk.visibleLength(text)}'}),
                    style: TextStyle(fontSize: 11, color: scheme.onSurface.withValues(alpha: .5))),
              ]),
            ),
            IconButton(
              tooltip: context.t(saved ? 'unsave' : 'save'),
              icon: Icon(saved ? Icons.star_rounded : Icons.star_border_rounded, color: saved ? AppColors.gold : null),
              onPressed: () => app.toggleFavorite(text),
            ),
            IconButton(
              tooltip: context.t('share'),
              icon: const Icon(Icons.share_rounded, size: 20),
              onPressed: () => SharePlus.instance.share(ShareParams(text: text)),
            ),
            IconButton(
              tooltip: context.t('copy'),
              icon: Icon(Icons.copy_rounded, color: scheme.primary),
              onPressed: () => copyStyled(context, text),
            ),
          ]),
        ),
      ),
    );
  }
}
