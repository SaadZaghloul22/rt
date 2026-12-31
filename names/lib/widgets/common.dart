import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/names.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';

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

/// Asks for a rating once, after a few useful moments. Takes no space otherwise.
class RateCard extends StatelessWidget {
  const RateCard({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: StorePrompts.card,
        builder: (context, show, _) => !show
            ? const SizedBox.shrink()
            : Card(
                key: const Key('rate-card'),
                margin: const EdgeInsets.only(top: 14),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.tr('rate_title'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(context.tr('rate_body'), style: const TextStyle(fontSize: 13, height: 1.5)),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      TextButton(key: const Key('rate-later'), onPressed: StorePrompts.closeCard, child: Text(context.tr('later'))),
                      TextButton(
                        onPressed: () async {
                          await StorePrompts.closeCard();
                          await StorePrompts.openStore();
                        },
                        child: Text(context.tr('rate_now'), style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ]),
                  ]),
                ),
              ),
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

class GenderBadge extends StatelessWidget {
  final String gender;
  const GenderBadge(this.gender, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = gender == 'm'
        ? AppColors.boy
        : gender == 'f'
            ? AppColors.girl
            : AppColors.calm;
    final label = context.t(gender == 'm' ? 'male' : gender == 'f' ? 'female' : 'unisex');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: .15), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color.lerp(color, Colors.black, .3))),
    );
  }
}

class NameTile extends StatelessWidget {
  final NameEntry name;
  final VoidCallback onTap;
  final Widget? trailing;
  const NameTile({super.key, required this.name, required this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final meaning = lang == 'en' && name.meaningEn.isNotEmpty ? name.meaningEn : name.meaningAr;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(name.ar, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  if (name.en.isNotEmpty)
                    Text(name.en, style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .55))),
                  GenderBadge(name.gender),
                  if (name.quran) const Icon(Icons.menu_book_rounded, size: 16, color: AppColors.gold),
                ]),
                const SizedBox(height: 4),
                Text(meaning, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, height: 1.55)),
              ]),
            ),
            ?trailing,
          ]),
        ),
      ),
    );
  }
}
