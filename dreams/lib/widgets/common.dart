import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/dictionary.dart';
import '../l10n/strings.dart';

class SourceBadge extends StatelessWidget {
  final Source source;
  const SourceBadge(this.source, {super.key});

  @override
  Widget build(BuildContext context) {
    final nab = source == Source.nabulsi;
    final color = nab ? AppColors.gold : AppColors.calm;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: BorderRadius.circular(20)),
      child: Text(
        context.t(nab ? 'nabulsi' : 'ibn_sirin'),
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color.lerp(color, Colors.black, .35)),
      ),
    );
  }
}

/// A snippet of [text] around [at] with the match highlighted.
class Snippet extends StatelessWidget {
  final String text;
  final int at;
  final int len;
  final int maxLines;
  const Snippet({super.key, required this.text, this.at = -1, this.len = 0, this.maxLines = 2});

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(fontSize: 13.5, height: 1.6, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .75));
    if (at < 0 || at + len > text.length) {
      return Text(text, maxLines: maxLines, overflow: TextOverflow.ellipsis, style: base);
    }
    final start = (at - 40).clamp(0, text.length);
    final cut = start > 0 ? text.indexOf(' ', start) : 0;
    final from = (cut < 0 || cut > at) ? start : cut + (start > 0 ? 1 : 0);
    return Text.rich(
      TextSpan(style: base, children: [
        if (from > 0) const TextSpan(text: '… '),
        TextSpan(text: text.substring(from, at)),
        TextSpan(
          text: text.substring(at, at + len),
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.onSurface,
            backgroundColor: AppColors.gold.withValues(alpha: .25),
          ),
        ),
        TextSpan(text: text.substring(at + len)),
      ]),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class EntryTile extends StatelessWidget {
  final Entry entry;
  final int at;
  final int len;
  final VoidCallback onTap;
  const EntryTile({super.key, required this.entry, required this.onTap, this.at = -1, this.len = 0});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text(entry.term,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 8),
                SourceBadge(entry.source),
              ]),
              const SizedBox(height: 4),
              Directionality(
                textDirection: TextDirection.rtl,
                child: Snippet(text: entry.text, at: at, len: len),
              ),
            ],
          ),
        ),
      ),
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
class AdabCard extends StatelessWidget {
  final bool good;
  const AdabCard({super.key, this.good = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = good ? ['adab_good'] : ['adab_1', 'adab_2', 'adab_3'];
    return Card(
      color: (good ? AppColors.calm : AppColors.indigo).withValues(alpha: .07),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(good ? Icons.wb_sunny_outlined : Icons.shield_moon_outlined, color: good ? AppColors.calm : scheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(context.t(good ? 'adab_good_title' : 'adab_title'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            ),
          ]),
          const SizedBox(height: 10),
          for (final k in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 7), child: Icon(Icons.circle, size: 6)),
                const SizedBox(width: 8),
                Expanded(child: Text(context.t(k), style: const TextStyle(height: 1.6))),
              ]),
            ),
          const SizedBox(height: 4),
          Text(context.t(good ? 'adab_hadith_good' : 'adab_hadith'),
              style: TextStyle(fontSize: 12.5, height: 1.7, color: scheme.onSurface.withValues(alpha: .7))),
        ]),
      ),
    );
  }
}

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
