import 'package:flutter/material.dart';

import '../data/brands.dart';
import '../store/remotes.dart';
import '../widgets/digits.dart';
import '../widgets/shell.dart';
import 'remote_menu.dart';

const _glass = Color(0xFFA9C4AE);
const _lcdInk = Color(0xFF1E3226);
const _lcdGhost = Color(0x1A1E3226);

const modeIcons = {
  AcMode.cool: Icons.ac_unit_rounded,
  AcMode.heat: Icons.wb_sunny_rounded,
  AcMode.dry: Icons.water_drop_rounded,
  AcMode.fan: Icons.air_rounded,
  AcMode.auto: Icons.autorenew_rounded,
};

class AcScreen extends StatelessWidget {
  final Remotes remotes;
  final String id;
  const AcScreen({super.key, required this.remotes, required this.id});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: remotes,
        builder: (context, _) {
          final all = remotes.all.where((r) => r.id == id);
          if (all.isEmpty) return const Scaffold();
          final r = all.first, code = acOf(remotes.codes, r.code);
          final s = r.ac.copy(temp: r.ac.temp < code.minTemp ? code.minTemp : null);
          final modes = [for (final m in AcMode.values) if (code.modes.contains(m.letter)) m];

          void set(AcState next) {
            final starting = next.on && !s.on;
            remotes.update(r.copy(ac: next));
            // Temperature, mode and fan of a unit that is off are only kept for the next start.
            if (next.on || s.on) remotes.sendAc(r.code, next, starting: starting);
          }

          const p = Plastic.white;
          return Scaffold(
            appBar: AppBar(title: Text(r.name), actions: [RemoteMenu(remotes: remotes, remote: r)]),
            body: SafeArea(
              child: SingleChildScrollView(
                child: Column(children: [
                  const NoIrCard(),
                  RemoteBody(plastic: p, children: [
                    AcGlass(state: s),
                    const SizedBox(height: 20),
                    Row(children: [
                      Expanded(
                        child: RubberKey(
                          key: const Key('power'),
                          plastic: p,
                          height: 132,
                          color: powerRed,
                          radius: const BorderRadius.all(Radius.circular(28)),
                          label: s.on ? 'إطفاء' : 'تشغيل',
                          onPressed: () => set(s.copy(on: !s.on)),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.power_settings_new_rounded, size: 44),
                            const SizedBox(height: 4),
                            Text(s.on ? 'إطفاء' : 'تشغيل', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                          ]),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(children: [
                          RubberKey(
                            key: const Key('temp+'),
                            plastic: p,
                            height: 59,
                            label: 'زوّد الحرارة',
                            onPressed: () => s.mode.hasTemp && s.temp < 30 ? set(s.copy(temp: s.temp + 1)) : null,
                            child: const Icon(Icons.keyboard_arrow_up_rounded, size: 40),
                          ),
                          const SizedBox(height: 14),
                          RubberKey(
                            key: const Key('temp-'),
                            plastic: p,
                            height: 59,
                            label: 'قلّل الحرارة',
                            onPressed: () => s.mode.hasTemp && s.temp > code.minTemp ? set(s.copy(temp: s.temp - 1)) : null,
                            child: const Icon(Icons.keyboard_arrow_down_rounded, size: 40),
                          ),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 18),
                    Row(children: [
                      Expanded(
                        child: RubberKey(
                          key: const Key('mode'),
                          plastic: p,
                          label: 'الوضع: ${s.mode.label}',
                          onPressed: () => set(s.copy(mode: modes[(modes.indexOf(s.mode) + 1) % modes.length])),
                          child: _Labelled(modeIcons[s.mode]!, 'الوضع'),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: RubberKey(
                          key: const Key('fan'),
                          plastic: p,
                          label: 'سرعة المروحة: ${fanLabels[s.fan]}',
                          onPressed: () => set(s.copy(fan: (s.fan + 1) % 4)),
                          child: const _Labelled(Icons.air_rounded, 'سرعة الهوا'),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 18),
                    Row(children: [
                      Expanded(
                        child: RubberKey(
                          key: const Key('quick-cool'),
                          plastic: p,
                          color: const Color(0xFF2F6FB5),
                          label: 'تبريد سريع 18 درجة',
                          onPressed: () => set(const AcState(on: true, temp: 18, fan: 3)),
                          child: const Text('تبريد سريع 18°'),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: RubberKey(
                          key: const Key('quick-sleep'),
                          plastic: p,
                          color: const Color(0xFF4B4F86),
                          label: 'نوم هادي 26 درجة',
                          onPressed: () => set(const AcState(on: true, temp: 26, fan: 1)),
                          child: const Text('نوم هادي 26°'),
                        ),
                      ),
                    ]),
                  ]),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(28, 0, 28, 24),
                    child: Text(
                      'الشاشة بتعرض آخر أمر اتبعت من هنا. لو شغّلت المكيف من ريموته الأصلي، دوس تشغيل مرة عشان الاتنين يبقوا زي بعض.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, height: 1.6, color: Color(0xFFB9BCD6)),
                    ),
                  ),
                ]),
              ),
            ),
          );
        },
      );
}

class _Labelled extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Labelled(this.icon, this.text);

  @override
  Widget build(BuildContext context) => FittedBox(
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon), const SizedBox(width: 8), Text(text)]),
      );
}

/// The remote's display.
class AcGlass extends StatelessWidget {
  final AcState state;
  final bool small;
  const AcGlass({super.key, required this.state, this.small = false});

  @override
  Widget build(BuildContext context) {
    final s = state, k = small ? .5 : 1.0;
    final ink = s.on ? _lcdInk : const Color(0x801E3226);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 18 * k, vertical: 14 * k),
      decoration: BoxDecoration(
        color: _glass,
        borderRadius: BorderRadius.circular(16 * k),
        border: Border.all(color: const Color(0xFF7E9A84), width: 2 * k),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(modeIcons[s.mode], size: 34 * k, color: ink),
            SizedBox(height: 4 * k),
            Text(s.on ? s.mode.label : 'مقفول', style: TextStyle(fontSize: 17 * k, fontWeight: FontWeight.w800, color: ink, height: 1.3)),
            SizedBox(height: 6 * k),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 1; i <= 3; i++)
                Container(
                  width: 7 * k,
                  height: (6 + 6.0 * i) * k,
                  margin: EdgeInsetsDirectional.only(end: 4 * k),
                  color: s.on && (s.fan == 0 || i <= s.fan) ? (s.fan == 0 ? ink.withValues(alpha: .45) : ink) : _lcdGhost,
                ),
              Text(fanLabels[s.fan], style: TextStyle(fontSize: 13 * k, fontWeight: FontWeight.w700, color: ink, height: 1.2)),
            ]),
          ]),
          SizedBox(width: 26 * k),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SegmentText(s.mode.hasTemp ? '${s.temp}' : '--', height: 98 * k, color: ink, ghost: _lcdGhost),
              Text('°C', style: TextStyle(fontSize: 22 * k, fontWeight: FontWeight.w800, color: ink, height: 1.2)),
            ]),
          ),
        ]),
      ),
    );
  }
}
