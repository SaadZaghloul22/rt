import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../core/links.dart';
import '../engine/zakat.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class FitrScreen extends StatelessWidget {
  const FitrScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.country;
    final f = Fitr(people: app.people, perPerson: app.perPerson, kgPerPerson: app.kgPerPerson);
    final cs = Theme.of(context).colorScheme;
    String kg(double v) => '${gramsText(v)} ${context.t('kg')}';

    return ListView(
      key: const Key('fitr-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        const RateCard(),
        GroupCard(
          icon: Icons.groups_outlined,
          title: context.t('fitr_people'),
          subtitle: context.t('fitr_people_sub'),
          children: [
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton.filledTonal(
                key: const Key('people-minus'),
                onPressed: app.people > 1 ? () => app.setPeople(app.people - 1) : null,
                icon: const Icon(Icons.remove),
              ),
              SizedBox(
                width: 80,
                child: Text('${app.people}', key: const Key('people-count'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
              ),
              IconButton.filledTonal(
                key: const Key('people-plus'),
                onPressed: app.people < 99 ? () => app.setPeople(app.people + 1) : null,
                icon: const Icon(Icons.add),
              ),
            ]),
          ],
        ),
        const SizedBox(height: 12),
        GroupCard(
          icon: Icons.scale_outlined,
          title: context.t('fitr_food'),
          subtitle: context.t('fitr_food_sub'),
          children: [
            const SizedBox(height: 4),
            SegmentedButton<double>(
              key: const Key('kg-switch'),
              segments: [
                ButtonSegment(value: 2.5, label: Text(kg(2.5))),
                ButtonSegment(value: 3.0, label: Text(kg(3.0))),
              ],
              selected: {app.kgPerPerson},
              onSelectionChanged: (s) => app.setKg(s.first),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GroupCard(
          icon: Icons.payments_outlined,
          title: context.t('fitr_money'),
          subtitle: context.t('fitr_money_sub'),
          children: [
            NumField(
              fieldKey: const Key('per-person'),
              value: app.perPerson,
              label: context.t('fitr_per_person'),
              suffix: c.currency,
              onChanged: app.setPerPerson,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          key: const Key('fitr-total'),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(22)),
          child: Column(children: [
            Text(context.t('fitr_total'), style: TextStyle(color: Colors.white.withValues(alpha: .9), fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            FittedBox(child: Text(kg(f.kg), style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900))),
            if (f.total > 0) ...[
              const SizedBox(height: 2),
              Text(context.t('or_value', {'v': moneyCur(f.total, c.decimals, c.currency)}),
                  key: const Key('fitr-money'), style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
            ],
          ]),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          icon: const Icon(Icons.ios_share),
          label: Text(context.t('share')),
          onPressed: () async {
            final lang = app.lang;
            final b = StringBuffer()
              ..writeln(tx(lang, 'fitr_share', {'n': '${f.people}'}))
              ..writeln(kg(f.kg));
            if (f.total > 0) b.writeln(tx(lang, 'or_value', {'v': moneyCur(f.total, c.decimals, c.currency)}));
            b
              ..writeln()
              ..write(tx(lang, 'share_app_text', {'url': storeUrl}));
            await SharePlus.instance.share(ShareParams(text: b.toString()));
            StorePrompts.success();
          },
        ),
        const SizedBox(height: 12),
        NoteBox(context.t('fitr_note_time'), icon: Icons.schedule),
        const SizedBox(height: 10),
        NoteBox(context.t('fitr_note_who'), icon: Icons.family_restroom),
        const SizedBox(height: 10),
        NoteBox(context.t('fitr_note_money'), icon: Icons.info_outline),
      ],
    );
  }
}
