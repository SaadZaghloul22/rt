import 'package:flutter/material.dart';

import '../core/say.dart';
import '../data/lamps.dart';
import '../services/store_prompts.dart';

class Tones {
  static const panel = Color(0xFF0B0E13);
  static const body = Color(0xFF161B23);
  static const raised = Color(0xFF232B37);
  static const line = Color(0xFF364152);
  static const text = Color(0xFFF1F4F8);
  static const soft = Color(0xFFA9B4C2);
}

/// A dashboard symbol in its lamp colour; [glow] draws the light around it.
class LampIcon extends StatelessWidget {
  final Lamp lamp;
  final double size;
  final bool glow;
  final Color? color;
  const LampIcon(this.lamp, {super.key, this.size = 36, this.glow = false, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? lamp.color;
    final image = Image.asset(lamp.asset, width: size, height: size, color: c, semanticLabel: lamp.name, gaplessPlayback: true);
    if (!glow) return image;
    return DecoratedBox(
      decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: c.withValues(alpha: .35), blurRadius: size * .45)]),
      child: image,
    );
  }
}

/// What the lamp means and what to do about it.
Future<void> showLamp(BuildContext context, Lamp lamp, {Widget? action}) {
  // Learning what a lamp means is what people come for.
  StorePrompts.success();
  return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Tones.body,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: LampDetails(lamp: lamp, action: action),
        ),
      ),
    );
}

class LampDetails extends StatelessWidget {
  final Lamp lamp;
  final Widget? action;
  const LampDetails({super.key, required this.lamp, this.action});

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Tones.panel, borderRadius: BorderRadius.circular(18)),
            child: LampIcon(lamp, size: 58, glow: true),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(lamp.name, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: Tones.text)),
              const SizedBox(height: 4),
              Text(lamp.urgency.label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: lamp.urgency.color)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Text(say('معناها', 'المعنى'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Tones.soft)),
        Text(lamp.meaning, style: const TextStyle(fontSize: 17, height: 1.6, color: Tones.text)),
        const SizedBox(height: 12),
        Text(say('تعمل إيه', 'ماذا تفعل'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Tones.soft)),
        Text(lamp.action, style: const TextStyle(fontSize: 17, height: 1.6, color: Tones.text)),
        if (action != null) Padding(padding: const EdgeInsets.only(top: 16), child: action),
        const SizedBox(height: 14),
        Text(say('ده المعنى العام. لو كتيّب عربيتك بيقول حاجة تانية، امشي ورا الكتيّب.', 'هذا هو المعنى العام. إن كان كتيّب سيارتك يقول غير ذلك فاتبع الكتيّب.'), style: TextStyle(fontSize: 13.5, color: Tones.soft)),
      ]);
}
