import 'package:flutter/material.dart';

import '../data/phrases.dart';
import '../data/words.dart';
import '../kit/kit.dart';
import 'common.dart';

/// Who speaks what. Shown first, and again from the language card.
class SetupScreen extends StatelessWidget {
  final Talk talk;
  const SetupScreen({super.key, required this.talk});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Pal.ground,
        body: ListenableBuilder(
          listenable: talk,
          builder: (context, _) => Column(children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(24, MediaQuery.paddingOf(context).top + 18, 24, 22),
              decoration: const BoxDecoration(color: Pal.orange, borderRadius: BorderRadius.vertical(bottom: Radius.circular(34))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('app'), style: const TextStyle(fontSize: 28, height: 1.5, fontWeight: FontWeight.w800, color: Colors.white)),
                Text(context.t('line'), style: const TextStyle(fontSize: 16, height: 1.5, color: Color(0xFFFFE9DC))),
              ]),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 18, 20, 18), children: [
                _title(context.t('mine')),
                _languages('mine', talk.mine, (l) => talk.choose(mine: l)),
                const SizedBox(height: 18),
                _title(context.t('theirs')),
                _languages('theirs', talk.theirs, (l) => talk.choose(theirs: l)),
                const SizedBox(height: 18),
                _person(context, 'iam', talk.meWoman, (w) => talk.choose(meWoman: w)),
                const SizedBox(height: 10),
                _person(context, 'they', talk.themWoman, (w) => talk.choose(themWoman: w)),
              ]),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                child: FilledButton(
                  key: const Key('start'),
                  style: FilledButton.styleFrom(backgroundColor: Pal.orange, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(56)),
                  onPressed: () {
                    final first = !talk.ready;
                    talk.choose(ready: true);
                    if (!first) Navigator.of(context).pop();
                  },
                  child: Text(context.t(talk.ready ? 'ok' : 'start')),
                ),
              ),
            ),
          ]),
        ),
      );

  Widget _title(String text) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Pal.ink)));

  Widget _languages(String group, String chosen, ValueChanged<String> onPick) => Wrap(spacing: 8, runSpacing: 6, children: [
        for (final l in spoken)
          ChoiceChip(
            key: Key('$group-$l'),
            label: Text(Lang.names[l]!),
            selected: l == chosen,
            showCheckmark: false,
            backgroundColor: Colors.white,
            selectedColor: group == 'mine' ? Pal.sun : const Color(0xFF9FD3DD),
            side: BorderSide(color: l == chosen ? Colors.transparent : const Color(0xFFEBD3C4)),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            labelStyle: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: Pal.ink),
            onSelected: (_) => onPick(l),
          ),
      ]);

  Widget _person(BuildContext context, String key, bool woman, ValueChanged<bool> onPick) => Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
        Text(context.t(key), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Pal.ink)),
        SegmentedButton<bool>(
          key: Key('who-$key'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: false, label: Text(context.t('man'))),
            ButtonSegment(value: true, label: Text(context.t('woman'))),
          ],
          selected: {woman},
          onSelectionChanged: (s) => onPick(s.first),
        ),
      ]);
}
