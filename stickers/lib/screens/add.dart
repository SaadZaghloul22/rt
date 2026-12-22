import 'dart:io';

import 'package:flutter/material.dart';

import '../data/packs.dart';
import '../services/store_prompts.dart';

const green = Color(0xFF0B6B3C);
const paper = Color(0xFFF1F7EC);
const ink = Color(0xFF17301F);

/// One sticker, from the app's assets or from the packs made on this phone.
class StickerImage extends StatelessWidget {
  final StickerPack pack;
  final String file;
  final double? size;
  const StickerImage({super.key, required this.pack, required this.file, this.size});

  @override
  Widget build(BuildContext context) {
    final width = ((size ?? 120) * MediaQuery.devicePixelRatioOf(context)).round();
    Widget broken(BuildContext _, Object _, StackTrace? _) => const Icon(Icons.broken_image_outlined);
    return pack.custom
        ? Image.file(File(file), width: size, height: size, cacheWidth: width, gaplessPlayback: true, errorBuilder: broken)
        : Image.asset(file, width: size, height: size, cacheWidth: width, gaplessPlayback: true, errorBuilder: broken);
  }
}

/// Opens WhatsApp's own "add stickers" screen, asking which WhatsApp when both are installed.
Future<bool> addToWhatsApp(BuildContext context, StickerBridge bridge, StickerPack pack) async {
  void say(String text) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));

  final targets = await bridge.targets();
  if (!context.mounted) return false;
  if (targets.isEmpty) {
    say('واتساب مش موجود على الموبايل ده. نزّله الأول وبعدين ضيف الملصقات.');
    return false;
  }
  var target = targets.first;
  if (targets.length > 1) {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(title: Text('تضيفها فين؟', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          for (final t in targets)
            ListTile(
              leading: Icon(t.endsWith('w4b') ? Icons.storefront_outlined : Icons.chat_outlined, color: green),
              title: Text(t.endsWith('w4b') ? 'واتساب بيزنس' : 'واتساب'),
              onTap: () => Navigator.of(c).pop(t),
            ),
        ]),
      ),
    );
    if (picked == null || !context.mounted) return false;
    target = picked;
  }
  final result = await bridge.add(pack, target);
  if (!context.mounted) return false;
  if (result == 'added') {
    say('اتضافت! هتلاقيها في واتساب جنب الإيموجي.');
    await StorePrompts.success();
    return true;
  }
  if (result == 'missing') say('نسخة واتساب دي مش بتقبل الملصقات. حدّثها وجرّب تاني.');
  if (result.startsWith('error')) say('واتساب رفض الباقة. جرّب تاني، ولو فضلت كده قولنا من «قيّم التطبيق».');
  return false;
}

class AddButton extends StatelessWidget {
  final bool added;
  final VoidCallback onTap;
  const AddButton({super.key, required this.added, required this.onTap});

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: added ? const Color(0xFFDCEBD5) : green,
          foregroundColor: added ? green : Colors.white,
          minimumSize: const Size(64, 48),
        ),
        onPressed: added ? null : onTap,
        icon: Icon(added ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded),
        label: Text(added ? 'مضافة في واتساب' : 'ضيفها لواتساب'),
      );
}
