import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';

final _num = NumberFormat('#,##0.##', 'en');
final _int = NumberFormat('#,##0', 'en');

/// 1234.5 → "1,234.5"; whole kWh without decimals.
String fmt(double v) => _num.format(v);
String fmtInt(double v) => _int.format(v.round());
String money(double v) => NumberFormat('#,##0.##', 'en').format(v);


/// Asks for a rating once, next to a finished division. Takes no space otherwise.
class RateCard extends StatelessWidget {
  const RateCard({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: StorePrompts.card,
        builder: (context, show, _) => !show
            ? const SizedBox.shrink()
            : Card(
                key: const Key('rate-card'),
                margin: const EdgeInsets.only(top: 8),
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

double? parseNum(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in s.trim().split('')) {
    final i = ar.indexOf(ch);
    final j = fa.indexOf(ch);
    if (i >= 0) {
      b.write(i);
    } else if (j >= 0) {
      b.write(j);
    } else if (ch == '٫' || ch == ',') {
      b.write(ch == '٫' ? '.' : '');
    } else {
      b.write(ch);
    }
  }
  return double.tryParse(b.toString());
}

Future<void> openLink(String url) async {
  final uri = Uri.parse(url);
  try {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) await launchUrl(uri);
  } catch (e) {
    debugPrint('link: $e');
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
      decoration: BoxDecoration(color: c.withValues(alpha: .09), borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: c),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, height: 1.6))),
      ]),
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

class SkeletonList extends StatelessWidget {
  final int count;
  const SkeletonList({super.key, this.count = 4});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.surfaceContainerHigh;
    return Column(children: [
      for (var i = 0; i < count; i++)
        Container(
          height: 70,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(18)),
        ),
    ]);
  }
}

