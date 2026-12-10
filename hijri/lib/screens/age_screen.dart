import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../core/links.dart';
import '../core/theme.dart';
import '../engine/calendar.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class AgeScreen extends StatelessWidget {
  const AgeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lang = app.lang;
    final cs = Theme.of(context).colorScheme;
    final today = dateOnly(DateTime.now());
    final birth = app.birth;
    final hBirth = birth != null && inRange(birth) ? toHijri(birth) : null;

    void setBirth(DateTime d, bool hijri) {
      final first = app.birth == null;
      app.setBirth(d, hijri: hijri);
      if (first) StorePrompts.success();
    }

    Widget row(String label, String value, {Key? key}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(label, style: TextStyle(color: cs.onSurface.withValues(alpha: .7), fontWeight: FontWeight.w600))),
            const SizedBox(width: 8),
            Flexible(child: Text(value, key: key, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w800))),
          ]),
        );

    final children = <Widget>[
      const RateCard(),
      Text(context.t('birth_date'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<bool>(
          key: const Key('birth-mode'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: false, label: Text(context.t('birth_g'))),
            ButtonSegment(value: true, label: Text(context.t('birth_h'))),
          ],
          selected: {app.birthHijri},
          onSelectionChanged: (s) => app.setBirthMode(s.first),
        ),
      ),
      const SizedBox(height: 10),
      if (!app.birthHijri)
        GregorianButton(
          buttonKey: const Key('birth-g'),
          value: birth,
          first: DateTime(1900),
          last: today,
          onChanged: (d) => setBirth(d, false),
          lang: lang,
        )
      else
        HijriPicker(
          key: const Key('birth-h'),
          value: hBirth ?? const HDate(1410, 1, 1),
          lang: lang,
          onChanged: (v) {
            final len = v.y >= minHijriYear && v.y <= maxHijriYear ? hijriMonthLength(v.y, v.m) : 30;
            final g = toGregorian(HDate(v.y, v.m, v.d > len ? len : v.d));
            if (g != null) setBirth(g, true);
          },
        ),
      const SizedBox(height: 16),
    ];

    if (birth == null) {
      children.add(NoteBox(context.t('age_need'), icon: Icons.cake_outlined));
    } else if (birth.isAfter(today)) {
      children.add(NoteBox(context.t('age_future'), icon: Icons.warning_amber_rounded, color: AppColors.warn));
    } else {
      final age = gregorianSpan(birth, today);
      final hToday = toHijri(today);
      final hAge = hBirth == null ? null : hijriSpan(hBirth, hToday);
      final days = daysBetween(birth, today);
      final months = age.years * 12 + age.months;
      final nextG = nextGregorianBirthday(birth, today);
      final nextH = hBirth == null ? null : nextHijriBirthday(hBirth, today);
      final birthdayToday = nextG == today || nextH == today;
      final ageText = spanText(lang, age);
      children.addAll([
        Container(
          key: const Key('age-card'),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(colors: [AppColors.indigo, AppColors.indigoDeep], begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: Column(children: [
            Text(context.t('age_greg'), style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(ageText, key: const Key('age'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, height: 1.4)),
            if (hAge != null) ...[
              const SizedBox(height: 6),
              Text('${context.t('age_hijri')}: ${spanText(lang, hAge)}',
                  key: const Key('age-hijri'), textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: .88), fontSize: 14.5, height: 1.5)),
            ],
            if (birthdayToday) ...[
              const SizedBox(height: 8),
              Text('🎉 ${context.t('bd_today')}', style: const TextStyle(color: AppColors.gold, fontSize: 17, fontWeight: FontWeight.w800)),
            ],
          ]),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(children: [
              row(context.t('born_on'), '${weekday(lang, birth)}\n${gregText(lang, birth)}${hBirth == null ? '' : '\n${hijriText(lang, hBirth)}'}'),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('totals'), style: TextStyle(fontWeight: FontWeight.w800, color: cs.primary)),
              row(context.t('total_months'), count(months, lang)),
              row(context.t('total_weeks'), count(days ~/ 7, lang)),
              row(context.t('total_days'), count(days, lang), key: const Key('total-days')),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('next_bd'), style: TextStyle(fontWeight: FontWeight.w800, color: cs.primary)),
              row(context.t('next_bd_g'), '${gregText(lang, nextG)}\n${relative(lang, nextG, today)}', key: const Key('next-g')),
              if (nextH != null) row(context.t('next_bd_h'), '${hijriText(lang, toHijri(nextH))}\n${relative(lang, nextH, today)}', key: const Key('next-h')),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          icon: const Icon(Icons.ios_share),
          label: Text(context.t('share')),
          onPressed: () async {
            await SharePlus.instance.share(ShareParams(text: '${tx(lang, 'age_share', {'age': ageText})}\n\n${tx(lang, 'share_app_text', {'url': storeUrl})}'));
            StorePrompts.success();
          },
        ),
      ]);
    }

    return ListView(key: const Key('age-list'), padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: children);
  }
}
