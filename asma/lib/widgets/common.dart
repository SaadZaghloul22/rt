import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/links.dart';
import '../core/theme.dart';
import '../data/names.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';

Future<void> openLink(String url) async {
  final uri = Uri.parse(url);
  try {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) await launchUrl(uri);
  } catch (e) {
    debugPrint('link: $e');
  }
}

/// Opens the store page through Play, falling back to the web page.
Future<void> rateApp() async {
  if (!await StorePrompts.openStore()) await openLink(storeUrl);
}

/// Arabic text of a name, in the calligraphic face.
TextStyle nameStyle(double size, {Color? color}) =>
    TextStyle(fontFamily: 'Amiri', fontSize: size, fontWeight: FontWeight.w700, height: 1.5, color: color);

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
      decoration: BoxDecoration(color: c.withValues(alpha: .09), borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: c),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, height: 1.6))),
      ]),
    );
  }
}

/// Number in an eight-pointed frame.
class NumberBadge extends StatelessWidget {
  final int n;
  final double size;
  final bool done;
  const NumberBadge(this.n, {super.key, this.size = 40, this.done = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        Transform.rotate(
          angle: .785398,
          child: Container(
            width: size * .72,
            height: size * .72,
            decoration: BoxDecoration(
              color: done ? AppColors.gold.withValues(alpha: .25) : cs.primary.withValues(alpha: .08),
              border: Border.all(color: done ? AppColors.gold : cs.primary.withValues(alpha: .35)),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        Container(
          width: size * .72,
          height: size * .72,
          decoration: BoxDecoration(
            color: done ? AppColors.gold.withValues(alpha: .25) : cs.primary.withValues(alpha: .08),
            border: Border.all(color: done ? AppColors.gold : cs.primary.withValues(alpha: .35)),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        Text('$n', style: TextStyle(fontSize: size * .3, fontWeight: FontWeight.w800, color: cs.onSurface)),
      ]),
    );
  }
}

/// A name in a list: number, Arabic, transliteration and meaning.
class NameTile extends StatelessWidget {
  final Name name;
  final VoidCallback onTap;
  const NameTile(this.name, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final fav = app.isFavorite(name.n);
    final ar = app.lang == 'ar';
    return Card(
      key: Key('name-${name.n}'),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 4, 8),
          child: Row(children: [
            NumberBadge(name.n, done: app.isLearned(name.n)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name.ar, style: nameStyle(23, color: cs.primary), maxLines: 1, overflow: TextOverflow.ellipsis),
                if (!ar) Text(name.lat, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: cs.onSurface.withValues(alpha: .7))),
                Text(name.meaning(app.lang), style: const TextStyle(fontSize: 13.5, height: 1.4), maxLines: 2, overflow: TextOverflow.ellipsis),
              ]),
            ),
            IconButton(
              tooltip: context.t(fav ? 'fav_remove' : 'fav_add'),
              icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: fav ? const Color(0xFFD0465E) : cs.outline),
              onPressed: () => app.toggleFavorite(name.n),
            ),
          ]),
        ),
      ),
    );
  }
}

/// One-time card asking for a rating on Google Play.
class RateCard extends StatelessWidget {
  const RateCard({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: StorePrompts.card,
        builder: (context, show, _) {
          if (!show) return const SizedBox.shrink();
          final cs = Theme.of(context).colorScheme;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              key: const Key('rate-card'),
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.gold.withValues(alpha: .5)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Text('⭐', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(context.t('rate_title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                ]),
                const SizedBox(height: 4),
                Text(context.t('rate_body'), style: TextStyle(fontSize: 12.5, height: 1.5, color: cs.onSurface.withValues(alpha: .75))),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  TextButton(onPressed: StorePrompts.closeCard, child: Text(context.t('later'))),
                  FilledButton.icon(
                    key: const Key('rate-now'),
                    icon: const Icon(Icons.star_rounded, size: 18),
                    onPressed: () {
                      StorePrompts.closeCard();
                      rateApp();
                    },
                    label: Text(context.t('rate_now')),
                  ),
                ]),
              ]),
            ),
          );
        },
      );
}
