import 'package:flutter/material.dart';

import '../data/brands.dart';
import '../store/remotes.dart';
import '../widgets/shell.dart';
import 'remote_menu.dart';

const _faces = <String, (IconData, String)>{
  'power': (Icons.power_settings_new_rounded, 'تشغيل'),
  'mute': (Icons.volume_off_rounded, 'كتم'),
  'source': (Icons.input_rounded, 'المصدر'),
  'menu': (Icons.menu_rounded, 'القايمة'),
  'home': (Icons.home_rounded, 'الرئيسية'),
  'back': (Icons.undo_rounded, 'رجوع'),
  'info': (Icons.info_outline_rounded, 'معلومات'),
  'guide': (Icons.view_list_rounded, 'الدليل'),
  'timer': (Icons.timer_outlined, 'مؤقت'),
  'mode': (Icons.tune_rounded, 'الوضع'),
  'speed': (Icons.air_rounded, 'السرعة'),
  'swing': (Icons.sync_alt_rounded, 'لف'),
  'play': (Icons.play_arrow_rounded, 'تشغيل / وقف'),
};

/// Televisions, receivers, fans, projectors and speakers. Only the buttons that the saved code
/// really has are drawn.
class KeysScreen extends StatefulWidget {
  final Remotes remotes;
  final String id;
  const KeysScreen({super.key, required this.remotes, required this.id});

  @override
  State<KeysScreen> createState() => _KeysScreenState();
}

class _KeysScreenState extends State<KeysScreen> {
  static const _p = Plastic.dark;
  bool _numbers = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.remotes,
        builder: (context, _) {
          final all = widget.remotes.all.where((r) => r.id == widget.id);
          if (all.isEmpty) return const Scaffold();
          final r = all.first;
          final has = buttonsOf(widget.remotes.codes, r.code).keys.toSet();
          void press(String b) => widget.remotes.press(r.code, b);

          Widget face(String b, {double height = 62}) => RubberKey(
                key: Key('key-$b'),
                plastic: _p,
                height: height,
                label: _faces[b]!.$2,
                onPressed: () => press(b),
                child: FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(_faces[b]!.$1),
                      Text(_faces[b]!.$2, style: TextStyle(fontSize: 12, color: _p.faint)),
                    ]),
                  ),
                ),
              );

          Widget row(List<String> keys) {
            final real = keys.where(has.contains).toList();
            if (real.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(children: [
                for (final (i, b) in real.indexed) ...[if (i > 0) const SizedBox(width: 12), Expanded(child: face(b))],
              ]),
            );
          }

          Widget rocker(String up, String down, String title, IconData plus, IconData minus) => Column(children: [
                RubberKey(
                  key: Key('key-$up'),
                  plastic: _p,
                  height: 64,
                  repeat: true,
                  label: '$title زيادة',
                  radius: const BorderRadius.vertical(top: Radius.circular(30), bottom: Radius.circular(8)),
                  onPressed: () => press(up),
                  child: Icon(plus, size: 30),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Text(title, style: TextStyle(color: _p.faint, fontWeight: FontWeight.w700, fontSize: 14)),
                ),
                RubberKey(
                  key: Key('key-$down'),
                  plastic: _p,
                  height: 64,
                  repeat: true,
                  label: '$title نقصان',
                  radius: const BorderRadius.vertical(top: Radius.circular(8), bottom: Radius.circular(30)),
                  onPressed: () => press(down),
                  child: Icon(minus, size: 30),
                ),
              ]);

          final volume = has.contains('vol+') && has.contains('vol-');
          final channel = has.contains('ch+') && has.contains('ch-');
          final pad = ['up', 'down', 'left', 'right', 'ok'].every(has.contains);
          final numbers = [for (var n = 0; n < 10; n++) '$n'].every(has.contains);

          return Scaffold(
            appBar: AppBar(title: Text(r.name), actions: [RemoteMenu(remotes: widget.remotes, remote: r)]),
            body: SafeArea(
              child: SingleChildScrollView(
                child: Column(children: [
                  const NoIrCard(),
                  RemoteBody(plastic: _p, children: [
                    Row(children: [
                      Expanded(
                        child: RubberKey(
                          key: const Key('key-power'),
                          plastic: _p,
                          color: powerRed,
                          height: 66,
                          label: 'تشغيل أو إطفاء',
                          onPressed: () => press('power'),
                          child: const Icon(Icons.power_settings_new_rounded, size: 34),
                        ),
                      ),
                      for (final b in const ['source', 'mute'])
                        if (has.contains(b)) ...[const SizedBox(width: 12), Expanded(child: face(b, height: 66))],
                    ]),
                    const SizedBox(height: 18),
                    if (r.kind == Kind.fan) row(const ['speed', 'swing']),
                    if (volume || channel) ...[
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (volume) Expanded(child: rocker('vol+', 'vol-', 'الصوت', Icons.add_rounded, Icons.remove_rounded)),
                        if (volume && channel) const SizedBox(width: 56),
                        if (channel)
                          Expanded(child: rocker('ch+', 'ch-', 'القناة', Icons.keyboard_arrow_up_rounded, Icons.keyboard_arrow_down_rounded)),
                      ]),
                      const SizedBox(height: 20),
                    ],
                    if (pad) ...[_Pad(press: press), const SizedBox(height: 18)],
                    row(const ['menu', 'home', 'back']),
                    row([if (r.kind != Kind.fan) 'play', 'info', 'guide', 'timer', 'mode']),
                    if (numbers) ...[
                      TextButton.icon(
                        key: const Key('numbers'),
                        onPressed: () => setState(() => _numbers = !_numbers),
                        icon: Icon(_numbers ? Icons.expand_less_rounded : Icons.dialpad_rounded, color: _p.ink),
                        label: Text(_numbers ? 'اخفي الأرقام' : 'أرقام القنوات', style: TextStyle(color: _p.ink, fontWeight: FontWeight.w700)),
                      ),
                      if (_numbers) _Numbers(press: press),
                    ],
                  ]),
                ]),
              ),
            ),
          );
        },
      );
}

class _Pad extends StatelessWidget {
  final void Function(String) press;
  const _Pad({required this.press});

  @override
  Widget build(BuildContext context) {
    const p = Plastic.dark;
    Widget arrow(String b, IconData icon, String label, Alignment at) => Align(
          alignment: at,
          child: SizedBox(
            width: 66,
            child: RubberKey(key: Key('key-$b'), plastic: p, height: 58, repeat: true, label: label, onPressed: () => press(b), child: Icon(icon, size: 34)),
          ),
        );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        width: 232,
        height: 210,
        child: Stack(children: [
          arrow('up', Icons.keyboard_arrow_up_rounded, 'فوق', Alignment.topCenter),
          arrow('down', Icons.keyboard_arrow_down_rounded, 'تحت', Alignment.bottomCenter),
          arrow('left', Icons.keyboard_arrow_left_rounded, 'شمال', Alignment.centerLeft),
          arrow('right', Icons.keyboard_arrow_right_rounded, 'يمين', Alignment.centerRight),
          Align(
            child: SizedBox(
              width: 72,
              child: RubberKey(
                key: const Key('key-ok'),
                plastic: p,
                height: 66,
                color: const Color(0xFF5560D9),
                label: 'موافق',
                onPressed: () => press('ok'),
                child: const Text('OK', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Numbers extends StatelessWidget {
  final void Function(String) press;
  const _Numbers({required this.press});

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: [
          for (final line in const [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'], ['', '0', '']])
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(children: [
                for (final (i, n) in line.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(
                    child: n.isEmpty
                        ? const SizedBox()
                        : RubberKey(
                            key: Key('key-$n'),
                            plastic: Plastic.dark,
                            height: 52,
                            label: n,
                            onPressed: () => press(n),
                            child: Text(n, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                          ),
                  ),
                ],
              ]),
            ),
        ]),
      );
}
