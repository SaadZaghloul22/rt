import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../engine/calendar.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';

/// The days shown for [month]: whole weeks, starting on [firstWeekday] (0 = Sunday).
List<DateTime> monthGrid(DateTime month, int firstWeekday) {
  final first = DateTime(month.year, month.month, 1);
  final lead = (first.weekday % 7 - firstWeekday + 7) % 7;
  final start = DateTime(first.year, first.month, 1 - lead);
  final daysIn = DateTime(month.year, month.month + 1, 0).day;
  final cells = ((lead + daysIn + 6) ~/ 7) * 7;
  return [for (var i = 0; i < cells; i++) DateTime(start.year, start.month, start.day + i)];
}

/// "Jumada al-Akhirah – Rajab 1448 AH" for the hijri months a Gregorian month spans.
String hijriSpanTitle(String lang, DateTime month) {
  final a = DateTime(month.year, month.month, 1), b = DateTime(month.year, month.month + 1, 0);
  if (!inRange(a) || !inRange(b)) return '';
  final ha = toHijri(a), hb = toHijri(b);
  final ah = tx(lang, 'ah');
  if (ha.y == hb.y && ha.m == hb.m) return '${hijriMonth(lang, ha.m)} ${ha.y} $ah'.trim();
  if (ha.y == hb.y) return '${hijriMonth(lang, ha.m)} – ${hijriMonth(lang, hb.m)} ${hb.y} $ah'.trim();
  return '${hijriMonth(lang, ha.m)} ${ha.y} – ${hijriMonth(lang, hb.m)} ${hb.y} $ah'.trim();
}

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => CalendarScreenState();
}

class CalendarScreenState extends State<CalendarScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);

  void shift(int k) => setState(() => month = DateTime(month.year, month.month + k));

  void showDay(BuildContext context, DateTime d) {
    final lang = context.read<AppState>().lang;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(weekday(lang, d), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            if (inRange(d)) Text(hijriText(lang, toHijri(d)), key: const Key('day-hijri'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            Text(gregText(lang, d), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(relative(lang, d, dateOnly(DateTime.now())), style: TextStyle(color: Theme.of(ctx).colorScheme.primary, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lang = app.lang;
    final cs = Theme.of(context).colorScheme;
    final loc = MaterialLocalizations.of(context);
    final firstWd = loc.firstDayOfWeekIndex;
    final days = monthGrid(month, firstWd);
    final today = dateOnly(DateTime.now());
    final names = [for (var i = 0; i < 7; i++) loc.narrowWeekdays[(firstWd + i) % 7]];
    final isThisMonth = month.year == today.year && month.month == today.month;

    return ListView(
      key: const Key('calendar-list'),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        Row(children: [
          IconButton(key: const Key('cal-prev'), onPressed: () => shift(-1), icon: const Icon(Icons.chevron_left)),
          Expanded(
            child: Column(children: [
              Text(monthYear(lang, month), key: const Key('cal-title'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text(hijriSpanTitle(lang, month), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: cs.primary, fontWeight: FontWeight.w700)),
            ]),
          ),
          IconButton(key: const Key('cal-next'), onPressed: () => shift(1), icon: const Icon(Icons.chevron_right)),
        ]),
        if (!isThisMonth)
          Center(
            child: TextButton.icon(
              key: const Key('cal-today'),
              icon: const Icon(Icons.today, size: 18),
              label: Text(context.t('today')),
              onPressed: () => setState(() => month = DateTime(today.year, today.month)),
            ),
          ),
        const SizedBox(height: 6),
        Row(children: [
          for (final n in names)
            Expanded(child: Center(child: Text(n, style: TextStyle(fontWeight: FontWeight.w800, color: cs.onSurface.withValues(alpha: .6))))),
        ]),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          childAspectRatio: .78,
          children: [
            for (final d in days)
              _DayCell(
                day: d,
                inMonth: d.month == month.month,
                isToday: d == today,
                hijri: inRange(d) ? toHijri(d) : null,
                lang: lang,
                onTap: () => showDay(context, d),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(context.t('cal_note'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: cs.onSurface.withValues(alpha: .65), height: 1.5)),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime day;
  final bool inMonth, isToday;
  final HDate? hijri;
  final String lang;
  final VoidCallback onTap;
  const _DayCell({required this.day, required this.inMonth, required this.isToday, required this.hijri, required this.lang, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final h = hijri;
    final firstOfMonth = h != null && h.d == 1;
    final friday = day.weekday == DateTime.friday;
    final fg = isToday ? Colors.white : (inMonth ? cs.onSurface : cs.onSurface.withValues(alpha: .3));
    return Material(
      color: isToday ? AppColors.indigo : (firstOfMonth && inMonth ? AppColors.gold.withValues(alpha: .18) : (inMonth ? cs.surface : Colors.transparent)),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: Key('day-${day.year}-${day.month}-${day.day}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('${day.day}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: friday && !isToday && inMonth ? cs.primary : fg)),
          if (h != null)
            Text(firstOfMonth ? hijriMonth(lang, h.m).split(' ').first : '${h.d}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: isToday ? AppColors.gold : (inMonth ? cs.primary.withValues(alpha: .8) : fg))),
        ]),
      ),
    );
  }
}
