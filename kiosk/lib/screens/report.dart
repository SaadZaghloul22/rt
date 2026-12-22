import 'package:flutter/material.dart';

import '../game/kiosk.dart';
import '../widgets/scene.dart';

/// The evening sheet: what the day brought.
class DayReport extends StatelessWidget {
  final Kiosk kiosk;
  final VoidCallback onDone;
  const DayReport({super.key, required this.kiosk, required this.onDone});

  @override
  Widget build(BuildContext context) {
    final k = kiosk, l = k.log, up = k.rep - l.repBefore;
    final best = l.sales + l.tips == k.bestDay && l.sales > 0 && k.day > 2;
    Widget row(String a, String b, [Color? c]) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Expanded(child: Text(a, style: const TextStyle(fontSize: 16, color: ink))),
            Text(b, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c ?? ink)),
          ]),
        );
    return Column(children: [
      const Awning(height: 40),
      Expanded(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Text('قفلنا يوم ${k.day - 1}', key: const Key('report'), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: ink)),
              if (best) const Text('أحسن يوم من يوم ما فتحت!', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: brick)),
              const SizedBox(height: 14),
              Container(
                constraints: const BoxConstraints(maxWidth: 420),
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
                child: Column(children: [
                  row('زباين اشتروا', '${l.served}'),
                  if (l.lost > 0) row('زباين مشيوا', '${l.lost}', brick),
                  const Divider(),
                  row('المبيعات', '${l.sales}'),
                  row('تمن البضاعة', '-${l.cost}'),
                  if (l.tips > 0) row('بقشيش وعطايا', '+${l.tips}', leaf),
                  if (l.mistakes > 0) row('فكة راحت بالغلط', '-${l.mistakes}', brick),
                  const Divider(),
                  row('المكسب', '${l.profit}', l.profit >= 0 ? leaf : brick),
                  if (l.lent > 0) row('اتكتب على النوتة', '${l.lent}'),
                  if (l.repaid > 0) row('سداد من النوتة', '+${l.repaid}', leaf),
                  const SizedBox(height: 6),
                  Row(children: [
                    const Expanded(child: Text('سمعة الكشك', style: TextStyle(fontSize: 16, color: ink))),
                    Stars(k.stars, size: 22),
                    const SizedBox(width: 6),
                    Text(up >= 0 ? '+$up' : '$up', textDirection: TextDirection.ltr, style: TextStyle(fontWeight: FontWeight.w800, color: up >= 0 ? leaf : brick)),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 16), child: BigButton('جهّز لبكرة', key: const Key('done'), icon: Icons.nights_stay_rounded, onPressed: onDone)),
    ]);
  }
}
