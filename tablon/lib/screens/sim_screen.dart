import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/say.dart';
import '../data/lamps.dart';
import '../kit/kit.dart';
import '../kit/sound.dart';
import '../sim/cluster.dart';
import '../widgets/dialect_tile.dart';
import '../widgets/gauges.dart';
import '../widgets/lamp_icon.dart';

class SimScreen extends StatefulWidget {
  final Cluster car;
  final SharedPreferences prefs;
  const SimScreen({super.key, required this.car, required this.prefs});

  @override
  State<SimScreen> createState() => _SimScreenState();
}

class _SimScreenState extends State<SimScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _soundClock = 0;
  bool _wasBlink = false;
  bool _wasCranking = false;
  bool _gasFinger = false;
  final _random = Random();
  String? _hint;
  Timer? _hintTimer;
  late int _style = (widget.prefs.getInt('style') ?? 0) % DialStyle.all.length;

  Cluster get car => widget.car;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _hintTimer?.cancel();
    car.gas = false;
    Sfx.stopAll();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _last = Duration.zero;
    } else {
      car.gas = false;
      Sfx.stopAll();
    }
  }

  void _onTick(Duration now) {
    final dt = _last == Duration.zero ? 0.0 : (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (car.power == Power.off && car.rpm == 0 && car.speed == 0 && !car.blinking) return;
    car.tick(dt);
    _sounds(dt);
  }

  void _sounds(double dt) {
    final cranking = car.power == Power.cranking;
    if (cranking && !_wasCranking) Sfx.play('starter');
    _wasCranking = cranking;
    final blink = car.blinking && car.blinkOn;
    if (blink != _wasBlink) {
      if (car.blinking || blink) Sfx.play(blink ? 'tick' : 'tock', volume: .7);
      _wasBlink = blink;
    }
    _soundClock += dt;
    if (_soundClock < .08) return;
    _soundClock = 0;
    if (car.running) {
      Sfx.loop('engine', rate: .55 + car.rpm / 4600, volume: (.28 + car.rpm / 11000).clamp(0, 1));
    } else {
      Sfx.stopLoop('engine');
    }
  }

  void _say(String? text) {
    if (text == null) return;
    HapticFeedback.mediumImpact();
    _hintTimer?.cancel();
    setState(() => _hint = text);
    _hintTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _hint = null);
    });
  }

  void _start() {
    HapticFeedback.lightImpact();
    final before = car.power;
    _say(car.pressStart());
    if (before == Power.off && car.power == Power.on && !car.belt) Sfx.play('chime', volume: .6);
  }

  void _lampTapped(Lamp lamp) => showLamp(
        context,
        lamp,
        action: car.faults.contains(lamp.id)
            ? FilledButton(
                key: const Key('repair'),
                onPressed: () {
                  car.repair(lamp.id);
                  Navigator.of(context).pop();
                },
                child: Text(say('صلّح العطل', 'أصلح العطل')),
              )
            : lamp.id == 'fuel'
            ? FilledButton(
                key: const Key('refuel'),
                onPressed: () {
                  car.set(() => car.fuel = 1);
                  Navigator.of(context).pop();
                },
                child: Text(say('فوّل التانك', 'املأ التانكي')),
              )
            : null,
      );

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Column(children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 0),
            child: Row(children: [
              const Expanded(
                child: Text('محاكي الطبلون', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Tones.text)),
              ),
              IconButton(
                key: const Key('fault'),
                tooltip: say('اعمل عطل مفاجئ', 'عطل مفاجئ'),
                onPressed: () {
                  if (!car.running) return _say(say('دوّر الموتور الأول، وبعدين جرّب عطل مفاجئ.', 'شغّل المحرك أولًا ثم جرّب عطلًا مفاجئًا.'));
                  final f = car.breakSomething(_random);
                  _say(f == null
                      ? say('كل الأعطال منوّرة! اضغط على اللمبات وصلّحها.', 'كل الأعطال مضيئة! اضغط على اللمبات وأصلحها.')
                      : say('في لمبة نوّرت. اضغط عليها واعرف تعمل إيه.', 'أضاءت لمبة. اضغط عليها لتعرف ماذا تفعل.'));
                },
                icon: const Icon(Icons.car_crash_outlined, color: Tones.soft),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: Sfx.muted,
                builder: (_, off, _) => IconButton(
                  key: const Key('mute'),
                  tooltip: off ? 'شغّل الصوت' : say('اقفل الصوت', 'أغلق الصوت'),
                  onPressed: () {
                    Sfx.muted.value = !off;
                    widget.prefs.setBool('muted', !off);
                    if (!off) Sfx.stopAll();
                  },
                  icon: Icon(off ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Tones.soft),
                ),
              ),
              IconButton(
                key: const Key('style'),
                tooltip: say('غيّر شكل العدادات', 'تغيير شكل العدادات'),
                onPressed: () {
                  setState(() => _style = (_style + 1) % DialStyle.all.length);
                  widget.prefs.setInt('style', _style);
                },
                icon: const Icon(Icons.palette_outlined, color: Tones.soft),
              ),
              IconButton(
                key: const Key('settings'),
                tooltip: 'الإعدادات',
                onPressed: () => showKitSettings(
                  context,
                  extra: const [DialectTile()],
                  about: say('لعبة للتعلم والتسلية، مش بتقرأ بيانات عربيتك.', 'لعبة للتعلم والتسلية، ولا تقرأ بيانات سيارتك.'),
                ),
                icon: const Icon(Icons.settings_rounded, color: Tones.soft),
              ),
            ]),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    _panel(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                      child: SizedBox(
                        height: 44,
                        child: Center(
                          child: ListenableBuilder(
                            listenable: car.discrete,
                            builder: (_, _) => Text(
                              _hint ?? _nextStep,
                              key: const Key('hint'),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: TextStyle(
                                  fontSize: 15, height: 1.35, fontWeight: FontWeight.w600, color: _hint == null ? Tones.soft : const Color(0xFFFFB020)),
                            ),
                          ),
                        ),
                      ),
                    ),
                    _switches(),
                    const SizedBox(height: 10),
                    _drive(),
                    const SizedBox(height: 12),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      );

  String get _nextStep => switch (car.power) {
        Power.off => say('دوس على الفرامل، وبعدين START.', 'اضغط الفرامل ثم START.'),
        Power.on => say('الكهربا شغالة. دوس فرامل وبعدين START.', 'الكهرباء تعمل. اضغط الفرامل ثم START.'),
        Power.cranking => say('بيدوّر...', 'يشتغل...'),
        Power.running => say('اضغط على أي لمبة منوّرة تعرف معناها.', 'اضغط على أي لمبة مضيئة لتعرف معناها.'),
      };

  // The dashboard keeps its real left and right whatever the language.
  Widget _panel() => Directionality(textDirection: TextDirection.ltr, child: _panelBox());

  Widget _panelBox() => Container(
        margin: const EdgeInsets.fromLTRB(8, 4, 8, 0),
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
        decoration: BoxDecoration(
          color: Tones.panel,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(54), bottom: Radius.circular(24)),
          border: Border.all(color: Tones.line, width: 1.5),
        ),
        child: Column(children: [
          AspectRatio(
            aspectRatio: 2.25,
            child: RepaintBoundary(child: CustomPaint(painter: DialsPainter(car, DialStyle.all[_style]), size: Size.infinite)),
          ),
          const SizedBox(height: 6),
          ListenableBuilder(
            listenable: car.discrete,
            builder: (context, _) {
              final lit = car.lit;
              return Wrap(alignment: WrapAlignment.center, spacing: 2, runSpacing: 2, children: [
                for (final id in _onPanel)
                  GestureDetector(
                    key: Key('panel-$id'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _lampTapped(lampOf(id)),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: LampIcon(lampOf(id), size: 29, glow: lit.contains(id), color: lit.contains(id) ? null : const Color(0xFF1D242F)),
                    ),
                  ),
              ]);
            },
          ),
        ]),
      );

  static const _onPanel = [
    'turn_left', 'high_beam', 'low_beam', 'fog_front', 'seatbelt', 'door', 'handbrake', 'brake', 'turn_right', //
    'engine', 'oil', 'battery', 'temp', 'abs', 'esp', 'airbag', 'steering', 'tpms', 'fuel',
  ];

  Widget _switches() => ListenableBuilder(
        listenable: car.discrete,
        builder: (context, _) => Directionality(
          textDirection: TextDirection.ltr,
          child: _switchGrid(),
        ),
      );

  Widget _switchGrid() => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
            _switch('turn_left', say('شمال', 'يسار'), car.left, car.toggleLeft),
            _switch('hazard', 'انتظار', car.hazard, () => car.set(() => car.hazard = !car.hazard)),
            _switch('turn_right', 'يمين', car.right, car.toggleRight),
            _switch('low_beam', say('واطي', 'منخفض'), car.low, () => car.set(() => car.low = !car.low)),
            _switch('high_beam', 'عالي', car.high, () => car.set(() => car.high = !car.high)),
            _switch('fog_front', say('شبورة', 'ضباب'), car.fog, () => car.set(() => car.fog = !car.fog)),
            _switch('seatbelt', 'الحزام', car.belt, () => car.set(() => car.belt = !car.belt)),
            _switch('door', 'الباب', car.doorOpen, () => car.set(() => car.doorOpen = !car.doorOpen)),
            _switch('handbrake', 'فرامل يد', car.handbrake, () => car.set(() => car.handbrake = !car.handbrake)),
          ]),
        );

  Widget _switch(String id, String label, bool on, VoidCallback onTap) => Semantics(
        button: true,
        toggled: on,
        child: Material(
          color: on ? Tones.line : Tones.raised,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: Key('sw-$id'),
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: SizedBox(
              width: 70,
              height: 62,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                LampIcon(lampOf(id), size: 27, color: on ? (id == 'seatbelt' ? const Color(0xFF36C978) : null) : Tones.soft),
                Text(label, style: TextStyle(fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w600, color: on ? Tones.text : Tones.soft)),
              ]),
            ),
          ),
        ),
      );

  Widget _drive() => ListenableBuilder(
        listenable: car.discrete,
        builder: (context, _) => Directionality(
          textDirection: TextDirection.ltr,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              _Pedal(
                key: const Key('brake'),
                label: car.brake ? say('ماسك', 'ممسوك') : 'فرامل',
                height: 104,
                down: car.brake,
                color: const Color(0xFFC6393F),
                onChanged: (d) => car.set(() => car.brake = d),
                latches: true,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(children: [
                  GestureDetector(
                    key: const Key('start'),
                    onTap: _start,
                    child: Container(
                      width: 92,
                      height: 92,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Tones.panel,
                        border: Border.all(color: car.power == Power.off ? Tones.line : (car.running ? const Color(0xFFC6393F) : const Color(0xFFFFB020)), width: 5),
                      ),
                      child: Text(car.running ? 'STOP\nENGINE' : 'START\nENGINE',
                          textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w800, color: Tones.text)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: Tones.panel, borderRadius: BorderRadius.circular(14)),
                    child: Row(children: [
                      for (final g in Gear.values)
                        Expanded(
                          child: GestureDetector(
                            key: Key('gear-${g.label}'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              _say(car.shift(g));
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 120),
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: car.gear == g ? const Color(0xFFFFB020) : Colors.transparent, borderRadius: BorderRadius.circular(11)),
                              child: Text(g.label, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: car.gear == g ? Tones.panel : Tones.soft)),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(width: 10),
              _Pedal(
                key: const Key('gas'),
                label: 'بنزين',
                height: 146,
                down: _gasFinger,
                color: const Color(0xFF36C978),
                onChanged: (d) {
                  _gasFinger = d;
                  car.set(() {
                    car.gas = d && car.running;
                    if (d) car.brake = false;
                  });
                  if (d && !car.running) _say(say('الموتور لسه مدارش.', 'المحرك لم يشتغل بعد.'));
                },
              ),
            ]),
          ),
        ),
      );
}

/// Held down like a real pedal. The brake also stays down after a quick tap, so one finger can start the car.
class _Pedal extends StatefulWidget {
  final String label;
  final double height;
  final bool down;
  final bool latches;
  final Color color;
  final ValueChanged<bool> onChanged;
  const _Pedal({super.key, required this.label, required this.height, required this.down, required this.color, required this.onChanged, this.latches = false});

  @override
  State<_Pedal> createState() => _PedalState();
}

class _PedalState extends State<_Pedal> {
  Duration _at = Duration.zero;
  bool _wasDown = false;

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          _at = e.timeStamp;
          _wasDown = widget.down;
          widget.onChanged(true);
        },
        onPointerUp: (e) => widget.onChanged(widget.latches && !_wasDown && e.timeStamp - _at < const Duration(milliseconds: 280)),
        onPointerCancel: (_) => widget.onChanged(false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          width: 78,
          height: widget.height,
          transform: Matrix4.translationValues(0, widget.down ? 5 : 0, 0),
          decoration: BoxDecoration(
            color: widget.down ? Color.lerp(widget.color, Tones.panel, .35) : Tones.raised,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: widget.color, width: 2.5),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (var i = 0; i < (widget.height > 120 ? 4 : 2); i++)
              Container(width: 46, height: 5, decoration: BoxDecoration(color: Tones.line, borderRadius: BorderRadius.circular(3))),
            Text(widget.label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tones.text)),
          ]),
        ),
      );
}
