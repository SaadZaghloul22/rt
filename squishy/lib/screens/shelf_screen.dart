import 'package:flutter/material.dart';

import '../game/shelf.dart';
import '../game/snacks.dart';
import '../game/warp.dart';
import '../widgets/cloth.dart';
import '../widgets/squishy_painter.dart';

class ShelfScreen extends StatelessWidget {
  final Shelf shelf;
  const ShelfScreen({super.key, required this.shelf});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: cream,
        appBar: AppBar(backgroundColor: cream, title: Text('الرف (${shelf.owned.length} من ${Shelf.all.length})')),
        body: SafeArea(
          child: CustomScrollView(slivers: [
            for (var look = 0; look < looks.length; look++) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                  child: Text(['العادية', 'الدهبية', 'بتاعة المجرّة'][look], style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 118, mainAxisExtent: 122, crossAxisSpacing: 8, mainAxisSpacing: 8),
                  itemCount: snacks.length,
                  itemBuilder: (context, i) => _Slot(shelf: shelf, piece: Piece(snacks[i], look)),
                ),
              ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ]),
        ),
      );
}

class _Slot extends StatelessWidget {
  final Shelf shelf;
  final Piece piece;
  const _Slot({required this.shelf, required this.piece});

  @override
  Widget build(BuildContext context) {
    final mine = shelf.owned.contains(piece.key);
    final chosen = shelf.current == piece;
    return Material(
      color: chosen ? const Color(0xFFFFE2BC) : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: Key('slot-${piece.key}'),
        borderRadius: BorderRadius.circular(18),
        onTap: mine
            ? () {
                shelf.show(piece);
                Navigator.of(context).pop();
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(children: [
            Expanded(child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: SquishyPainter(piece, Warp(), hidden: !mine)))),
            FittedBox(child: Text(mine ? piece.snack.name : '؟', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: mine ? ink : const Color(0xFFA98C78)))),
          ]),
        ),
      ),
    );
  }
}
