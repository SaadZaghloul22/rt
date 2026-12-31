import 'package:flutter/material.dart';

import '../core/say.dart';
import '../data/cases.dart';
import '../data/lamps.dart';
import '../services/store_prompts.dart';
import '../widgets/lamp_icon.dart';

/// "A lamp came on": pick its colour, then what it looks like, and read what it means.
class FinderScreen extends StatefulWidget {
  const FinderScreen({super.key});

  @override
  State<FinderScreen> createState() => _FinderScreenState();
}

class _FinderScreenState extends State<FinderScreen> {
  LampColor? _color;
  Shape? _shape;

  @override
  Widget build(BuildContext context) {
    final found = findLamps(color: _color, shape: _shape);
    final started = _color != null || _shape != null;
    return Scaffold(
      backgroundColor: Tones.body,
      appBar: AppBar(backgroundColor: Tones.body, title: Text(say('نوّرت عندي لمبة', 'أضاءت عندي لمبة'))),
      body: CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          sliver: SliverList.list(children: [
            _Title(say('لونها إيه؟', 'ما لونها؟')),
            Row(children: [
              for (final c in LampColor.values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Material(
                      color: _color == c ? c.color.withValues(alpha: .22) : Tones.raised,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: _color == c ? c.color : Colors.transparent, width: 2)),
                      child: InkWell(
                        key: Key('color-${c.name}'),
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setState(() => _color = _color == c ? null : c),
                        child: SizedBox(
                          height: 84,
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(Icons.circle, color: c.color, size: 28),
                            const SizedBox(height: 4),
                            Text(c.label,
                                textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, height: 1.25, fontWeight: FontWeight.w700, color: Tones.text)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 14),
            _Title(say('شكلها فيه إيه؟', 'ماذا يوجد في شكلها؟')),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in Shape.values)
                ChoiceChip(
                  key: Key('shape-${s.name}'),
                  avatar: Icon(s.icon, size: 19, color: _shape == s ? Tones.panel : Tones.soft),
                  label: Text(s.label),
                  labelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 14.5, fontWeight: FontWeight.w700, color: _shape == s ? Tones.panel : Tones.text),
                  selected: _shape == s,
                  showCheckmark: false,
                  selectedColor: const Color(0xFFFFB020),
                  backgroundColor: Tones.raised,
                  side: BorderSide.none,
                  onSelected: (v) => setState(() => _shape = v ? s : null),
                ),
            ]),
            const SizedBox(height: 16),
            _Title(
              !started
                  ? say('اختار اللون أو الشكل، أو دوّر في اللمبات كلها', 'اختر اللون أو الشكل، أو ابحث في كل اللمبات')
                  : say('اضغط على اللي شبه لمبتك', 'اضغط على ما يشبه لمبتك'),
            ),
            if (found.otherColor)
              Text(
                say('مفيش بالشكل ده باللون اللي اخترته، فدي نفس الشكل بلون تاني.', 'لا يوجد هذا الشكل باللون الذي اخترته، وهذه بالشكل نفسه ولون آخر.'),
                key: const Key('other-color'),
                style: const TextStyle(fontSize: 14, height: 1.5, color: Tones.soft),
              ),
          ]),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 130, mainAxisExtent: 126, crossAxisSpacing: 10, mainAxisSpacing: 10),
            itemCount: found.lamps.length,
            itemBuilder: (context, i) {
              final l = found.lamps[i];
              return Material(
                color: Tones.panel,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  key: Key('found-${l.id}'),
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => showLamp(context, l),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
                    child: Column(children: [
                      LampIcon(l, size: 52, glow: started),
                      Expanded(
                        child: Center(
                          child: Text(l.name,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13.5, height: 1.3, fontWeight: FontWeight.w700, color: Tones.text)),
                        ),
                      ),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _Title extends StatelessWidget {
  final String text;
  const _Title(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Text(text, style: const TextStyle(fontSize: 17, height: 1.4, fontWeight: FontWeight.w800, color: Tones.text)),
      );
}

/// Common situations, each opening to its likely cause and what to do.
class CasesScreen extends StatelessWidget {
  const CasesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Tones.body,
        appBar: AppBar(backgroundColor: Tones.body, title: Text(say('مشاكل بتحصل كتير', 'مشاكل شائعة'))),
        body: ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
          itemCount: lampCases.length + 1,
          itemBuilder: (context, i) {
            if (i == lampCases.length) {
              return Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  say('دي أسباب عامة. الكشف عند فني، وكتيّب عربيتك هو المرجع الأول.', 'هذه أسباب عامة. الفحص عند فني، وكتيّب سيارتك هو المرجع الأول.'),
                  style: const TextStyle(fontSize: 13.5, height: 1.6, color: Tones.soft),
                ),
              );
            }
            final c = lampCases[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: Tones.raised,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  key: Key('case-${c.id}'),
                  shape: const Border(),
                  iconColor: Tones.text,
                  collapsedIconColor: Tones.soft,
                  tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  onExpansionChanged: (open) {
                    if (open) StorePrompts.success();
                  },
                  title: Text(c.title, style: const TextStyle(fontSize: 16.5, height: 1.4, fontWeight: FontWeight.w800, color: Tones.text)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(children: [
                      for (final id in c.show) Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: LampIcon(lampOf(id), size: 24)),
                      Expanded(
                        child: Text(c.urgency.label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.urgency.color)),
                      ),
                    ]),
                  ),
                  children: [
                    const Text('السبب', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Tones.soft)),
                    Text(c.why, style: const TextStyle(fontSize: 16, height: 1.6, color: Tones.text)),
                    const SizedBox(height: 10),
                    Text(say('تعمل إيه', 'ماذا تفعل'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Tones.soft)),
                    Text(c.todo, style: const TextStyle(fontSize: 16, height: 1.6, color: Tones.text)),
                  ],
                ),
              ),
            );
          },
        ),
      );
}
