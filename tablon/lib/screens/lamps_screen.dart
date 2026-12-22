import 'package:flutter/material.dart';

import '../data/lamps.dart';
import '../widgets/lamp_icon.dart';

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
          padding: EdgeInsets.fromLTRB(18, 10, 18, 2),
          child: Text('معنى لمبات الطبلون', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Tones.text)),
        ),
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
