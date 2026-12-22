import 'package:flutter/material.dart';

import '../data/designs.dart';
import '../data/packs.dart';
import '../services/store_prompts.dart';
import 'add.dart';
import 'home_screen.dart';
import 'pack_screen.dart';

class MakerScreen extends StatefulWidget {
  final StickerBridge bridge;
  const MakerScreen({super.key, required this.bridge});

  @override
  State<MakerScreen> createState() => _MakerScreenState();
}

class _MakerScreenState extends State<MakerScreen> {
  final _field = TextEditingController();
  bool _busy = false;

  String get _name => _field.text.trim();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _make() async {
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final ok = await widget.bridge.make(_name);
    final mine = ok ? await widget.bridge.custom() : const <StickerPack>[];
    if (!mounted) return;
    setState(() => _busy = false);
    if (mine.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('مقدرناش نحفظ الباقة. اتأكد إن في مساحة فاضية وجرّب تاني.'), behavior: SnackBarBehavior.floating));
      return;
    }
    await StorePrompts.success();
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => PackScreen(pack: mine.last, bridge: widget.bridge)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: paper,
        appBar: AppBar(backgroundColor: paper, title: const Text('ملصقات باسمك')),
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextField(
                key: const Key('name'),
                controller: _field,
                maxLength: 16,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: ink),
                decoration: InputDecoration(
                  labelText: 'اكتب الاسم',
                  counterText: '',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFBFD3B8))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFBFD3B8))),
                ),
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 190, crossAxisSpacing: 10, mainAxisSpacing: 10),
                itemCount: designs.length,
                itemBuilder: (_, i) => Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFFD9E8D0), borderRadius: BorderRadius.circular(18)),
                  child: RepaintBoundary(child: CustomPaint(painter: DesignPainter(designs[i], _name.isEmpty ? 'اسمك' : _name))),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('make'),
                  onPressed: _name.isEmpty || _busy ? null : _make,
                  child: _busy
                      ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3))
                      : Text(_name.isEmpty ? 'اكتب الاسم الأول' : 'اعمل الـ12 ملصق'),
                ),
              ),
            ),
          ]),
        ),
      );
}
