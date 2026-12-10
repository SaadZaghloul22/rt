import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../core/links.dart';
import '../core/theme.dart';
import '../engine/calendar.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';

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

/// Day / month / year of a hijri date.
class HijriPicker extends StatelessWidget {
  final HDate value;
  final ValueChanged<HDate> onChanged;
  final String lang;
  const HijriPicker({super.key, required this.value, required this.onChanged, required this.lang});

  @override
  Widget build(BuildContext context) {
    Widget box(String label, Widget child, int flex) => Expanded(
          flex: flex,
          child: InputDecorator(
            decoration: InputDecoration(labelText: label, isDense: true, contentPadding: const EdgeInsets.fromLTRB(12, 6, 6, 6)),
            child: DropdownButtonHideUnderline(child: child),
          ),
        );
    return Row(children: [
      box(
        tx(lang, 'day'),
        DropdownButton<int>(
          key: const Key('h-day'),
          isExpanded: true,
          isDense: true,
          value: value.d,
          items: [for (var d = 1; d <= 30; d++) DropdownMenuItem(value: d, child: Text('$d'))],
          onChanged: (v) => onChanged(HDate(value.y, value.m, v!)),
        ),
        2,
      ),
      const SizedBox(width: 8),
      box(
        tx(lang, 'month'),
        DropdownButton<int>(
          key: const Key('h-month'),
          isExpanded: true,
          isDense: true,
          value: value.m,
          items: [for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text(hijriMonth(lang, m), overflow: TextOverflow.ellipsis))],
          onChanged: (v) => onChanged(HDate(value.y, v!, value.d)),
        ),
        4,
      ),
      const SizedBox(width: 8),
      box(
        tx(lang, 'year'),
        DropdownButton<int>(
          key: const Key('h-year'),
          isExpanded: true,
          isDense: true,
          value: value.y.clamp(minHijriYear, maxHijriYear),
          menuMaxHeight: 360,
          items: [for (var y = maxHijriYear; y >= minHijriYear; y--) DropdownMenuItem(value: y, child: Text('$y'))],
          onChanged: (v) => onChanged(HDate(v!, value.m, value.d)),
        ),
        3,
      ),
    ]);
  }
}

/// A button showing a Gregorian date; opens the date picker.
class GregorianButton extends StatelessWidget {
  final DateTime? value;
  final DateTime first, last;
  final ValueChanged<DateTime> onChanged;
  final String lang;
  final Key? buttonKey;
  const GregorianButton({super.key, required this.value, required this.first, required this.last, required this.onChanged, required this.lang, this.buttonKey});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      key: buttonKey,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        alignment: AlignmentDirectional.centerStart,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        side: BorderSide(color: cs.outlineVariant),
      ),
      icon: const Icon(Icons.calendar_month_outlined),
      label: Text(value == null ? tx(lang, 'pick_date') : '${weekday(lang, value!)} · ${gregText(lang, value!)}',
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
      onPressed: () async {
        final now = DateTime.now();
        var init = value ?? now;
        if (init.isBefore(first)) init = first;
        if (init.isAfter(last)) init = last;
        final d = await showDatePicker(context: context, initialDate: init, firstDate: first, lastDate: last);
        if (d != null) onChanged(d);
      },
    );
  }
}

/// Big card with today's hijri and Gregorian dates.
class TodayCard extends StatelessWidget {
  final String lang;
  const TodayCard({super.key, required this.lang});

  @override
  Widget build(BuildContext context) {
    final now = dateOnly(DateTime.now());
    final h = toHijri(now);
    return Container(
      key: const Key('today-card'),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(colors: [AppColors.indigo, AppColors.indigoDeep], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Column(children: [
        Row(children: [
          const Icon(Icons.today, color: AppColors.gold, size: 18),
          const SizedBox(width: 6),
          Text(tx(lang, 'today'), style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800)),
          const Spacer(),
          Text(weekday(lang, now), style: TextStyle(color: Colors.white.withValues(alpha: .85), fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        FittedBox(child: Text(hijriText(lang, h), key: const Key('today-hijri'), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900))),
        Text(gregText(lang, now), style: TextStyle(color: Colors.white.withValues(alpha: .85), fontSize: 16, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
