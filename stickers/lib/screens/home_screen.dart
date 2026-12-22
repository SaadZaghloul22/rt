import 'package:flutter/material.dart';

import '../data/designs.dart';
import '../data/packs.dart';
import '../kit/kit.dart';
import 'add.dart';
import 'maker_screen.dart';
import 'pack_screen.dart';

class HomeScreen extends StatefulWidget {
  final List<StickerPack> packs;
  final StickerBridge bridge;
  const HomeScreen({super.key, required this.packs, required this.bridge});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<StickerPack> _mine = const [];
  Set<String> _added = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The user may have removed a pack inside WhatsApp meanwhile.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final mine = await widget.bridge.custom();
    final added = <String>{};
    for (final p in [...mine, ...widget.packs]) {
      if ((await widget.bridge.addedIn(p.id)).isNotEmpty) added.add(p.id);
    }
    if (!mounted) return;
    setState(() {
      _mine = mine.reversed.toList();
      _added = added;
    });
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    await _refresh();
  }

  Future<void> _add(StickerPack p) async {
    await addToWhatsApp(context, widget.bridge, p);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: paper,
        body: SafeArea(
          bottom: false,
          child: ListView(padding: EdgeInsets.fromLTRB(16, 6, 16, 20 + MediaQuery.paddingOf(context).bottom), children: [
            Row(children: [
              const Expanded(child: Text('ملصقات ضحك', style: TextStyle(fontSize: 30, height: 1.4, fontWeight: FontWeight.w800, color: ink))),
              IconButton(
                key: const Key('settings'),
                tooltip: 'الإعدادات',
                onPressed: () => showKitSettings(context, about: 'كل الرسومات من تصميمنا. التطبيق مستقل، ومش تابع لواتساب ولا شركة ميتا.'),
                icon: const Icon(Icons.settings_rounded, color: ink),
              ),
            ]),
            const SizedBox(height: 6),
            _MakerCard(onTap: () => _push(MakerScreen(bridge: widget.bridge))),
            const RateCard(title: 'الملصقات عجبتك؟'),
            for (final p in [..._mine, ...widget.packs])
              _PackCard(pack: p, added: _added.contains(p.id), onAdd: () => _add(p), onOpen: () => _push(PackScreen(pack: p, bridge: widget.bridge))),
          ]),
        ),
      );
}

class _MakerCard extends StatelessWidget {
  final VoidCallback onTap;
  const _MakerCard({required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: green,
        borderRadius: BorderRadius.circular(26),
        child: InkWell(
          key: const Key('maker'),
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 12, 16),
            child: Row(children: [
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('ملصقات باسمك', style: TextStyle(fontSize: 25, height: 1.35, fontWeight: FontWeight.w800, color: Colors.white)),
                  Text('اكتب أي اسم، وخد 12 ملصق جاهزين.', style: TextStyle(fontSize: 15.5, height: 1.5, color: Colors.white)),
                  SizedBox(height: 10),
                  Text('اعمل باقتك', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFFFFC93C))),
                ]),
              ),
              SizedBox.square(dimension: 128, child: CustomPaint(painter: DesignPainter(designs.first, 'اسمك'))),
            ]),
          ),
        ),
      );
}

class DesignPainter extends CustomPainter {
  final Design design;
  final String name;
  const DesignPainter(this.design, this.name);

  @override
  void paint(Canvas canvas, Size size) => design.paint(canvas, size, name);

  @override
  bool shouldRepaint(DesignPainter old) => old.name != name || old.design != design;
}

class _PackCard extends StatelessWidget {
  final StickerPack pack;
  final bool added;
  final VoidCallback onAdd;
  final VoidCallback onOpen;
  const _PackCard({required this.pack, required this.added, required this.onAdd, required this.onOpen});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          child: InkWell(
            key: Key('pack-${pack.id}'),
            borderRadius: BorderRadius.circular(24),
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(pack.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink))),
                  Text('${pack.files.length} ملصق', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF587060))),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  for (final f in pack.files.take(4))
                    Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: AspectRatio(aspectRatio: 1, child: StickerImage(pack: pack, file: f)))),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: AddButton(key: Key('add-${pack.id}'), added: added, onTap: onAdd)),
                  const SizedBox(width: 10),
                  TextButton(onPressed: onOpen, child: const Text('شوفها كلها', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700))),
                ]),
              ]),
            ),
          ),
        ),
      );
}
