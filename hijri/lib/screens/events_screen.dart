import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../engine/calendar.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

const occasionIcons = {
  Occasion.newYear: Icons.auto_awesome,
  Occasion.ashura: Icons.water_drop_outlined,
  Occasion.ramadan: Icons.nightlight_round,
  Occasion.lastTen: Icons.star_outline_rounded,
  Occasion.fitr: Icons.celebration_outlined,
  Occasion.dhulHijjah: Icons.terrain_outlined,
  Occasion.arafah: Icons.landscape_outlined,
  Occasion.adha: Icons.volunteer_activism_outlined,
};

class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lang = app.lang;
    final cs = Theme.of(context).colorScheme;
    final today = dateOnly(DateTime.now());
    final list = upcoming(today, count: 10);
    return ListView(
      key: const Key('events-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        NoteBox(context.t('events_note'), icon: Icons.nights_stay_outlined),
        const SizedBox(height: 12),
        for (final (i, e) in list.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              key: Key('event-$i'),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: i == 0 ? null : cs.surface,
                gradient: i == 0
                    ? const LinearGradient(colors: [AppColors.indigo, AppColors.indigoDeep], begin: Alignment.topLeft, end: Alignment.bottomRight)
                    : null,
                borderRadius: BorderRadius.circular(18),
                border: i == 0 ? null : Border.all(color: cs.outlineVariant),
              ),
              child: Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: (i == 0 ? AppColors.gold : cs.primary).withValues(alpha: .16), borderRadius: BorderRadius.circular(14)),
                  child: Icon(occasionIcons[e.occasion], color: i == 0 ? AppColors.gold : cs.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.t('ev_${e.occasion.name}'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: i == 0 ? Colors.white : null)),
                    Text(hijriText(lang, e.hijri), style: TextStyle(fontWeight: FontWeight.w700, color: i == 0 ? AppColors.gold : cs.primary)),
                    Text('${weekday(lang, e.date)} · ${gregText(lang, e.date)}',
                        style: TextStyle(fontSize: 13, color: i == 0 ? Colors.white.withValues(alpha: .8) : cs.onSurface.withValues(alpha: .7))),
                  ]),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  constraints: const BoxConstraints(maxWidth: 110),
                  decoration: BoxDecoration(color: (i == 0 ? Colors.white : cs.primary).withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
                  child: Text(relative(lang, e.date, today),
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: i == 0 ? Colors.white : cs.primary)),
                ),
              ]),
            ),
          ),
      ],
    );
  }
}
