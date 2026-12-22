import 'package:flutter/material.dart';

import '../data/shapes.dart';
import '../data/state.dart';
import '../data/styles.dart';
import '../kit/kit.dart';
import '../services/store_prompts.dart';
import '../widgets/common.dart';
import '../widgets/portrait.dart';

class ResultScreen extends StatefulWidget {
  final LookState look;
  const ResultScreen({super.key, required this.look});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  Kind _kind = Kind.hair;

  LookState get look => widget.look;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => StorePrompts.success());
  }

  static String _label(Kind k) => switch (k) { Kind.hair => 'قصات', Kind.beard => 'دقن', Kind.scarf => 'طرحة', Kind.glasses => 'نضارات' };

  /// The haircut every other suggestion is drawn with.
  String get _hair => advice[look.shape]!.of(Kind.hair, woman: look.person.woman).first.$1;

  Portrait _drawing(String id) {
    final shape = look.shape!;
    final p = look.person;
    return switch (_kind) {
      Kind.hair => Portrait(shape, p, hair: id),
      Kind.beard => Portrait(shape, p, hair: _hair, beard: id),
      Kind.scarf => Portrait(shape, p, scarf: id),
      Kind.glasses => Portrait(shape, p, hair: _hair, glasses: id),
    };
  }

  void _open(String id, String why) {
    final style = stylesById[id]!;
    final card = GlobalKey();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Shop.cream,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            RepaintBoundary(
              key: card,
              child: Container(
                color: Shop.cream,
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
                child: Column(children: [
                  SizedBox(height: 300, child: CustomPaint(size: Size.infinite, painter: _drawing(id))),
                  const SizedBox(height: 10),
                  Text(style.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, height: 1.3, fontWeight: FontWeight.w800, color: Shop.ink)),
                  Text('للوش ال${look.shape!.label}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Shop.red)),
                ]),
              ),
            ),
            _Fact('ليه تليق', why),
            _Fact(_kind == Kind.hair && !look.person.woman ? 'تقول إيه للحلاق' : 'إزاي', style.how),
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const Key('share'),
              style: FilledButton.styleFrom(backgroundColor: Shop.navy),
              onPressed: () => shareCard(card, '${style.name}: ${style.how}\n${Kit.of(context).storeUrl}', file: 'style.png'),
              icon: const Icon(Icons.share_rounded),
              label: const Text('ابعتها للحلاق أو لصاحبك'),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _change() async {
    final picked = await showModalBottomSheet<FaceShape>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Shop.cream,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
          child: SizedBox(
            height: 440,
            child: GridView.count(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: .82,
              children: [
                for (final s in FaceShape.values)
                  ShapeTile(key: Key('pick-${s.name}'), shape: s, person: look.person, on: s == look.shape, onTap: () => Navigator.of(c).pop(s)),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked != null) look.found(picked);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: look,
        builder: (context, _) {
          final shape = look.shape!;
          final woman = look.person.woman;
          final kinds = [Kind.hair, woman ? Kind.scarf : Kind.beard, Kind.glasses];
          if (!kinds.contains(_kind)) _kind = Kind.hair;
          final tips = advice[shape]!;
          final list = tips.of(_kind, woman: woman);
          return Scaffold(
            backgroundColor: Shop.cream,
            appBar: AppBar(backgroundColor: Shop.cream, title: Text('وشك ${shape.label}')),
            body: SafeArea(
              child: CustomScrollView(slivers: [
                const SliverToBoxAdapter(child: Pole()),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Row(children: [
                      SizedBox(width: 96, height: 118, child: CustomPaint(painter: Portrait(shape, look.person, plain: true))),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(shape.look, style: const TextStyle(fontSize: 15.5, height: 1.55, color: Shop.ink)),
                          TextButton(
                            key: const Key('change'),
                            style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: Shop.red),
                            onPressed: _change,
                            child: const Text('مش ده شكل وشي؟ غيّره', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                          ),
                        ]),
                      ),
                    ]),
                  ),
                ),
                SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 10), child: PersonBar(look: look))),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: Row(children: [
                      for (final k in kinds)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Material(
                              color: _kind == k ? Shop.red : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                key: Key('kind-${k.name}'),
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => setState(() => _kind = k),
                                child: SizedBox(
                                  height: 46,
                                  child: Center(child: Text(_label(k), style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: _kind == k ? Colors.white : Shop.ink))),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid.builder(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 230, mainAxisExtent: 292, crossAxisSpacing: 12, mainAxisSpacing: 12),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final (id, why) = list[i];
                      return Material(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Shop.line)),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: Key('style-$id'),
                          onTap: () => _open(id, why),
                          child: Column(children: [
                            Expanded(
                              child: Container(
                                color: const Color(0xFFDCE6EE),
                                width: double.infinity,
                                child: ClipRect(child: CustomPaint(size: Size.infinite, painter: _drawing(id))),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                              child: Column(children: [
                                FittedBox(child: Text(stylesById[id]!.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Shop.ink))),
                                SizedBox(
                                  height: 42,
                                  child: Text(why, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, height: 1.45, color: Color(0xFF46566A))),
                                ),
                              ]),
                            ),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: const Color(0xFFFFE9E2), borderRadius: BorderRadius.circular(18)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.do_not_disturb_alt_rounded, color: Shop.red),
                      const SizedBox(width: 10),
                      Expanded(child: Text('خفف من: ${woman ? tips.avoidWomen : tips.avoidMen}', style: const TextStyle(fontSize: 15.5, height: 1.55, color: Shop.ink))),
                    ]),
                  ),
                ),
              ]),
            ),
          );
        },
      );
}

class _Fact extends StatelessWidget {
  final String title;
  final String text;
  const _Fact(this.title, this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Shop.red)),
          Text(text, style: const TextStyle(fontSize: 17, height: 1.55, color: Shop.ink)),
        ]),
      );
}
