import 'dart:math';

import 'package:flutter/material.dart';

import '../game/kiosk.dart';

const cream = Color(0xFFFBF1DE);
const brick = Color(0xFFC8452D);
const wood = Color(0xFF9A6536);
const woodDark = Color(0xFF6E431F);
const ink = Color(0xFF3B2417);
const leaf = Color(0xFF1E8A78);
const honey = Color(0xFFF2B134);

/// The striped awning over the window.
class Awning extends StatelessWidget {
  final double height;
  const Awning({super.key, this.height = 34});

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(double.infinity, height), painter: const _AwningPainter());
}

class _AwningPainter extends CustomPainter {
  const _AwningPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final n = max(7, (size.width / 44).round()), w = size.width / n, r = w / 2, h = size.height - r;
    for (var i = 0; i < n; i++) {
      final p = Paint()..color = i.isEven ? brick : cream;
      final path = Path()
        ..addRect(Rect.fromLTWH(i * w, 0, w + .5, h))
        ..addArc(Rect.fromCircle(center: Offset(i * w + r, h), radius: r), 0, pi);
      canvas.drawPath(path, p);
    }
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 5), Paint()..color = const Color(0x33000000));
  }

  @override
  bool shouldRepaint(_AwningPainter old) => false;
}

/// The street through the window, with whoever stands there. It gets later as the day goes on.
class WindowScene extends StatelessWidget {
  final Kiosk kiosk;
  const WindowScene({super.key, required this.kiosk});

  @override
  Widget build(BuildContext context) {
    final v = kiosk.now, t = kiosk.visits == 0 ? 0.0 : kiosk.gone / kiosk.visits;
    final dusk = Color.lerp(const Color(0x00FF9A3C), const Color(0x66B0461F), ((t - .45) / .55).clamp(0, 1))!;
    return LayoutBuilder(builder: (context, box) {
      final h = box.maxHeight, person = min(h * .84, box.maxWidth * .62);
      return ClipRect(
        child: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/art/street.png', fit: BoxFit.cover, alignment: Alignment.bottomCenter, gaplessPlayback: true),
          ColoredBox(color: dusk),
          Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: EdgeInsets.only(left: max(0, box.maxWidth * .02)),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, a) => SlideTransition(
                  position: Tween(begin: const Offset(-.35, .12), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
                  child: FadeTransition(opacity: a, child: child),
                ),
                child: v == null
                    ? const SizedBox()
                    : SizedBox(
                        key: ValueKey(kiosk.gone * 2 + (kiosk.step == Step.bye ? 0 : 0)),
                        height: person,
                        child: Image.asset(v.who.picture(kiosk.mood), gaplessPlayback: true, fit: BoxFit.contain),
                      ),
              ),
            ),
          ),
          const Align(alignment: Alignment.topCenter, child: Awning()),
        ]),
      );
    });
  }
}

/// What the customer says, with the order as pictures under it.
class Bubble extends StatelessWidget {
  final Kiosk kiosk;
  const Bubble({super.key, required this.kiosk});

  @override
  Widget build(BuildContext context) {
    final v = kiosk.now;
    if (v == null) return const SizedBox();
    final showOrder = kiosk.step == Step.order;
    return AnimatedSize(
      duration: const Duration(milliseconds: 160),
      alignment: Alignment.topRight,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(topLeft: Radius.circular(18), topRight: Radius.circular(18), bottomRight: Radius.circular(18), bottomLeft: Radius.circular(3)),
          boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 3))],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(v.who.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brick, height: 1.3)),
          Text(kiosk.line, key: const Key('line'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: ink, height: 1.45)),
          if (showOrder) ...[
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in v.order.entries) OrderChip(id: e.key, count: e.value, done: (kiosk.tray[e.key] ?? 0) == e.value),
            ]),
          ],
        ]),
      ),
    );
  }
}

class OrderChip extends StatelessWidget {
  final String id;
  final int count;
  final bool done;
  const OrderChip({super.key, required this.id, required this.count, required this.done});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(color: done ? const Color(0xFFCDEBDD) : cream, borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/art/g_$id.png', width: 28, height: 28),
          const SizedBox(width: 4),
          Text('$count', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink, height: 1.1)),
        ]),
      );
}

class Stars extends StatelessWidget {
  final double value;
  final double size;
  final Color color;
  const Stars(this.value, {super.key, this.size = 18, this.color = honey});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'السمعة ${value.toStringAsFixed(1)} من 5',
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 1; i <= 5; i++)
            Icon(value >= i - .25 ? Icons.star_rounded : (value >= i - .75 ? Icons.star_half_rounded : Icons.star_outline_rounded), size: size, color: color),
        ]),
      );
}

/// A banknote or coin with its value.
class NoteView extends StatelessWidget {
  final int value;
  final double width;
  const NoteView(this.value, {super.key, this.width = 62});

  static const _colors = {5: Color(0xFF7D8F5B), 10: Color(0xFFC0715A), 20: Color(0xFF4E8F86), 50: Color(0xFFA5683A), 100: Color(0xFF7A5CA0)};

  @override
  Widget build(BuildContext context) {
    final c = _colors[value]!;
    return Container(
      width: width,
      height: width * .56,
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6), border: Border.all(color: Color.lerp(c, Colors.white, .45)!, width: 2.5)),
      alignment: Alignment.center,
      child: Text('$value', style: TextStyle(fontSize: width * .3, fontWeight: FontWeight.w800, color: Colors.white, height: 1.1)),
    );
  }
}

/// A chunky button that looks pressed when it is.
class BigButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final Color color;
  final IconData? icon;
  final double height;
  const BigButton(this.text, {super.key, required this.onPressed, this.color = leaf, this.icon, this.height = 54});

  @override
  Widget build(BuildContext context) {
    final on = onPressed != null, c = on ? color : const Color(0xFFCFC2AC);
    return Material(
      color: c,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onPressed,
        child: Container(
          constraints: BoxConstraints(minHeight: height),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          alignment: Alignment.center,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, color: Colors.white, size: 24), const SizedBox(width: 8)],
            Flexible(
              child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: on ? Colors.white : const Color(0xFF7C705C), height: 1.25)),
            ),
          ]),
        ),
      ),
    );
  }
}
