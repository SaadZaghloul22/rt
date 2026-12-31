import 'package:flutter/material.dart';

import '../core/say.dart';
import '../data/lamps.dart';
import '../kit/kit.dart';
import '../widgets/lamp_icon.dart';
import 'finder_screen.dart';

class LampsScreen extends StatefulWidget {
  const LampsScreen({super.key});

  @override
  State<LampsScreen> createState() => _LampsScreenState();
}

class _LampsScreenState extends State<LampsScreen> {
  Urgency? _only;

  @override
  Widget build(BuildContext context) {
    final shown = lamps.where((l) => _only == null || l.urgency == _only).toList();
    return SafeArea(
      bottom: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 10, 18, 0),
          child: Text('معنى لمبات الطبلون', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Tones.text)),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 18),
          child: Text('التابلوه • الدشبول • عدادات السيارة', style: TextStyle(fontSize: 13.5, color: Tones.soft)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: _Door(
                  key: const Key('open-finder'),
                  icon: Icons.search_rounded,
                  color: const Color(0xFFFFB020),
                  text: say('نوّرت عندي لمبة', 'أضاءت عندي لمبة'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FinderScreen())),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Door(
                  key: const Key('open-cases'),
                  icon: Icons.car_repair_rounded,
                  color: const Color(0xFF4AA3FF),
                  text: say('مشاكل بتحصل كتير', 'مشاكل شائعة'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CasesScreen())),
                ),
              ),
            ]),
          ),
        ),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: RateCard()),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(children: [
            for (final u in [null, ...Urgency.values])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  key: Key('filter-${u?.name ?? 'all'}'),
                  label: Text(u?.label ?? 'الكل'),
                  labelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 14.5, fontWeight: FontWeight.w700, color: _only == u ? Tones.panel : (u?.color ?? Tones.text)),
                  selected: _only == u,
                  showCheckmark: false,
                  selectedColor: u?.color ?? Tones.text,
                  backgroundColor: Tones.raised,
                  side: BorderSide.none,
                  onSelected: (_) => setState(() => _only = u),
                ),
              ),
          ]),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 140, mainAxisExtent: 128, crossAxisSpacing: 10, mainAxisSpacing: 10),
            itemCount: shown.length,
            itemBuilder: (context, i) {
              final l = shown[i];
              return Material(
                color: Tones.panel,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  key: Key('lamp-${l.id}'),
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => showLamp(context, l),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
                    child: Column(children: [
                      LampIcon(l, size: 50),
                      Expanded(
                        child: Center(
                          child: Text(l.name,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: const TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w700, color: Tones.text)),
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

class _Door extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  final VoidCallback onTap;
  const _Door({super.key, required this.icon, required this.color, required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Tones.raised,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(width: 8),
              Expanded(child: Text(text, style: const TextStyle(fontSize: 15, height: 1.35, fontWeight: FontWeight.w800, color: Tones.text))),
            ]),
          ),
        ),
      );
}
