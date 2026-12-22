import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ir/ir.dart';

/// The plastic of the remotes: a white one for air conditioners, a charcoal one for the rest.
class Plastic {
  final Color body;
  final Color edge;
  final Color key;
  final Color keyEdge;
  final Color ink;
  final Color faint;
  const Plastic(this.body, this.edge, this.key, this.keyEdge, this.ink, this.faint);

  static const white = Plastic(Color(0xFFF6F3EA), Color(0xFFCFCABA), Color(0xFFE4DFD0), Color(0xFFC2BCA9), Color(0xFF2A2D3A), Color(0xFF6C6A5E));
  static const dark = Plastic(Color(0xFF262833), Color(0xFF0E0F16), Color(0xFF3A3D4B), Color(0xFF1B1D26), Color(0xFFF2F2F5), Color(0xFFA6A9B8));
}

const powerRed = Color(0xFFE5452F);

/// The body of a remote with its light at the top; the light blinks with every signal.
class RemoteBody extends StatelessWidget {
  final Plastic plastic;
  final List<Widget> children;
  const RemoteBody({super.key, required this.plastic, required this.children});

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Container(
            margin: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            decoration: BoxDecoration(
              color: plastic.body,
              borderRadius: BorderRadius.circular(40),
              border: Border(bottom: BorderSide(color: plastic.edge, width: 6)),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [const IrLight(), const SizedBox(height: 14), ...children]),
          ),
        ),
      );
}

class IrLight extends StatefulWidget {
  const IrLight({super.key});

  @override
  State<IrLight> createState() => _IrLightState();
}

class _IrLightState extends State<IrLight> with SingleTickerProviderStateMixin {
  late final _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);

  @override
  void initState() {
    super.initState();
    Ir.sent.addListener(_blink);
  }

  void _blink() => _glow.forward(from: 0);

  @override
  void dispose() {
    Ir.sent.removeListener(_blink);
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _glow,
        builder: (context, _) {
          final on = 1 - _glow.value;
          return Container(
            width: 46,
            height: 12,
            decoration: BoxDecoration(
              color: Color.lerp(const Color(0xFF4B1D22), const Color(0xFFFF5A45), on),
              borderRadius: BorderRadius.circular(6),
              boxShadow: [BoxShadow(color: Color.fromRGBO(255, 90, 69, on * .9), blurRadius: 22 * on, spreadRadius: 4 * on)],
            ),
          );
        },
      );
}

/// A rubber key. Sinks while held; with [repeat] it keeps firing like a real volume key.
class RubberKey extends StatefulWidget {
  final Plastic plastic;
  final VoidCallback onPressed;
  final Widget child;
  final String label;
  final bool repeat;
  final Color? color;
  final BorderRadius radius;
  final double height;
  const RubberKey({
    super.key,
    required this.plastic,
    required this.onPressed,
    required this.child,
    required this.label,
    this.repeat = false,
    this.color,
    this.radius = const BorderRadius.all(Radius.circular(18)),
    this.height = 58,
  });

  @override
  State<RubberKey> createState() => _RubberKeyState();
}

class _RubberKeyState extends State<RubberKey> {
  bool _down = false;
  Timer? _timer;

  void _fire() {
    HapticFeedback.lightImpact();
    widget.onPressed();
  }

  void _press(bool down) {
    _timer?.cancel();
    if (_down != down) setState(() => _down = down);
    if (down && widget.repeat) {
      _timer = Timer(const Duration(milliseconds: 500), () {
        _fire();
        _timer = Timer.periodic(const Duration(milliseconds: 260), (_) => _fire());
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.plastic, color = widget.color ?? p.key;
    final edge = widget.color == null ? p.keyEdge : Color.lerp(color, Colors.black, .35)!;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      onTap: _fire,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: _fire,
        child: Container(
          height: widget.height,
          padding: EdgeInsets.only(top: _down ? 3 : 0),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: widget.radius,
              boxShadow: [BoxShadow(color: edge, offset: Offset(0, _down ? 1 : 4))],
            ),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: widget.color == null ? p.ink : Colors.white, fontWeight: FontWeight.w700, fontSize: 14, height: 1.2),
              textAlign: TextAlign.center,
              child: IconTheme.merge(data: IconThemeData(color: widget.color == null ? p.ink : Colors.white, size: 25), child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Explains why nothing happens on a phone without a transmitter.
class NoIrCard extends StatelessWidget {
  const NoIrCard({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: Ir.available,
        builder: (context, ok, _) => ok
            ? const SizedBox.shrink()
            : Container(
                key: const Key('no-ir'),
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: const Color(0xFF5A2430), borderRadius: BorderRadius.circular(20)),
                child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('موبايلك مفيهوش باعث أشعة تحت حمراء (IR)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                  SizedBox(height: 4),
                  Text(
                    'الريموت بيشتغل بلمبة أشعة صغيرة بتكون في طرف الموبايل من فوق. من غيرها التطبيق مش هيقدر يتحكم في الأجهزة. تقدر تتفرج على الريموتات، بس مش هتبعت إشارة.',
                    style: TextStyle(fontSize: 14, height: 1.6, color: Color(0xFFFFE3E0)),
                  ),
                ]),
              ),
      );
}
