import 'package:flutter/material.dart';

import '../data/shapes.dart';
import '../data/state.dart';
import 'portrait.dart';

class Shop {
  static const navy = Color(0xFF1F3A5F);
  static const red = Color(0xFFD64545);
  static const cream = Color(0xFFFBF6EE);
  static const line = Color(0xFFE3D8C8);
  static const ink = Color(0xFF1B2A3D);
}

/// The barber-pole stripe used as the app's divider.
class Pole extends StatelessWidget {
  final double height;
  const Pole({super.key, this.height = 14});

  @override
  Widget build(BuildContext context) => SizedBox(height: height, width: double.infinity, child: const CustomPaint(painter: _Stripes()));
}

class _Stripes extends CustomPainter {
  const _Stripes();

  @override
  void paint(Canvas canvas, Size s) {
    canvas.clipRect(Offset.zero & s);
    canvas.drawRect(Offset.zero & s, Paint()..color = Colors.white);
    final h = s.height;
    var red = true;
    for (var x = -h; x < s.width + h; x += h * 1.7) {
      canvas.drawPath(
        Path()
          ..moveTo(x, h)
          ..lineTo(x + h, 0)
          ..lineTo(x + h * 1.8, 0)
          ..lineTo(x + h * .8, h)
          ..close(),
        Paint()..color = red ? Shop.red : Shop.navy,
      );
      red = !red;
    }
  }

  @override
  bool shouldRepaint(_Stripes old) => false;
}

/// Man or woman, skin and hair colour for the drawings.
class PersonBar extends StatelessWidget {
  final LookState look;
  const PersonBar({super.key, required this.look});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: look,
        builder: (context, _) => Wrap(spacing: 16, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SegmentedButton<bool>(
            key: const Key('who'),
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: Shop.navy,
              selectedForegroundColor: Colors.white,
              textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            segments: const [ButtonSegment(value: false, label: Text('رجالي')), ButtonSegment(value: true, label: Text('حريمي'))],
            selected: {look.person.woman},
            onSelectionChanged: (s) => look.edit(woman: s.first),
          ),
          _dots('skin', Tint.skins, look.person.skin, (i) => look.edit(skin: i)),
          _dots('hair', Tint.hairs, look.person.hair, (i) => look.edit(hair: i)),
        ]),
      );

  Widget _dots(String id, List<Color> colors, int on, ValueChanged<int> pick) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (final (i, c) in colors.indexed)
          Semantics(
            button: true,
            selected: i == on,
            label: id == 'skin' ? 'لون البشرة ${i + 1}' : 'لون الشعر ${i + 1}',
            child: GestureDetector(
              key: Key('$id-$i'),
              behavior: HitTestBehavior.opaque,
              onTap: () => pick(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: i == on ? Shop.red : Colors.white, width: 3)),
                ),
              ),
            ),
          ),
      ]);
}

class ShapeTile extends StatelessWidget {
  final FaceShape shape;
  final Person person;
  final bool on;
  final VoidCallback onTap;
  const ShapeTile({super.key, required this.shape, required this.person, required this.onTap, this.on = false});

  @override
  Widget build(BuildContext context) => Material(
        color: on ? const Color(0xFFFFE3DC) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: on ? Shop.red : Shop.line, width: on ? 2 : 1)),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
            child: Column(children: [
              Expanded(child: CustomPaint(size: Size.infinite, painter: Portrait(shape, person, plain: true))),
              FittedBox(child: Text(shape.label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Shop.ink))),
            ]),
          ),
        ),
      );
}
