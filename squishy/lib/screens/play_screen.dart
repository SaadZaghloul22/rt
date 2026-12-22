import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../ads/ads.dart';
import '../game/shelf.dart';
import '../game/warp.dart';
import '../kit/kit.dart';
import '../kit/sound.dart';
import '../services/store_prompts.dart';
import '../widgets/cloth.dart';
import '../widgets/squishy_painter.dart';
import 'box_dialog.dart';
import 'shelf_screen.dart';

class PlayScreen extends StatefulWidget {
  final Shelf shelf;
  const PlayScreen({super.key, required this.shelf});

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> with SingleTickerProviderStateMixin {
  final _warp = Warp();
  final _frame = ValueNotifier<int>(0);
  final _fingers = <int, Press>{};
  final _from = <int, Offset>{};
  final _random = Random();
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  Shelf get shelf => widget.shelf;

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = _last == Duration.zero ? 1 / 60 : min(.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    _warp.tick(dt, shelf.current.snack.rise);
    _frame.value++;
    // Nothing moves any more: stop drawing until the next touch.
    if (_warp.still) _ticker.stop();
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _down(PointerDownEvent e, Size size) {
    final at = (e.localPosition - size.center(Offset.zero)) / SquishyPainter.unit(size);
    if (at.distance > 1.35 || _fingers.length >= 5) return;
    final p = Press(at);
    _fingers[e.pointer] = p;
    _from[e.pointer] = at;
    _warp.presses.add(p);
    HapticFeedback.lightImpact();
    Sfx.play('squish${_random.nextInt(3) + 1}', rate: .9 + _random.nextDouble() * .3);
    _wake();
  }

  void _move(PointerMoveEvent e, Size size) {
    final p = _fingers[e.pointer];
    if (p == null) return;
    final d = (e.localPosition - size.center(Offset.zero)) / SquishyPainter.unit(size) - _from[e.pointer]!;
    // The further it is pulled the harder it holds.
    final n = d.distance;
    p.pull = n < 1e-6 ? Offset.zero : d / n * (.62 * (1 - exp(-n * 1.3)));
  }

  void _up(int pointer, {bool count = true}) {
    final p = _fingers.remove(pointer);
    _from.remove(pointer);
    if (p == null) return;
    final full = p.depth > .55;
    p.release();
    _wake();
    if (!full || !count) return;
    HapticFeedback.selectionClick();
    Sfx.play('release', volume: .5);
    shelf.squeezed();
  }

  Future<void> _openBox() async {
    final got = shelf.open();
    if (got == null) return;
    await showBox(context, got);
    if (!mounted) return;
    Ads.onBreak();
    if (shelf.owned.length % 4 == 0) await StorePrompts.success();
  }

  void _openShelf() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShelfScreen(shelf: shelf)));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: shelf,
        builder: (context, _) => Scaffold(
          body: Cloth(
            piece: shelf.current,
            child: SafeArea(
              child: Column(children: [
                _top(),
                Expanded(child: _stage()),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 18), child: RateCard(title: 'مريح للأعصاب؟')),
                _bottom(),
              ]),
            ),
          ),
        ),
      );

  Widget _top() => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 8, 6, 0),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(shelf.current.name, key: const Key('name'), style: const TextStyle(fontSize: 30, height: 1.3, fontWeight: FontWeight.w800, color: ink)),
              Text('${shelf.total} عصرة لحد دلوقتي', key: const Key('total'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink)),
            ]),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: Sfx.muted,
            builder: (_, off, _) => IconButton(
              key: const Key('mute'),
              tooltip: off ? 'شغّل الصوت' : 'اقفل الصوت',
              onPressed: () {
                Sfx.muted.value = !off;
                shelf.prefs.setBool('muted', !off);
              },
              icon: Icon(off ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: ink),
            ),
          ),
          IconButton(
            key: const Key('settings'),
            tooltip: 'الإعدادات',
            onPressed: () => showKitSettings(context, about: 'كل الأشكال والأصوات من صنعنا. مفيش حاجة بتتباع جوه اللعبة.'),
            icon: const Icon(Icons.settings_rounded, color: ink),
          ),
        ]),
      );

  Widget _stage() => LayoutBuilder(
        builder: (context, box) {
          final side = min(box.maxWidth, box.maxHeight);
          final size = Size(side, side);
          return Center(
            child: SizedBox.fromSize(
              size: size,
              child: Listener(
                key: const Key('squishy'),
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) => _down(e, size),
                onPointerMove: (e) => _move(e, size),
                onPointerUp: (e) => _up(e.pointer),
                onPointerCancel: (e) => _up(e.pointer, count: false),
                child: CustomPaint(
                  painter: const PlatePainter(),
                  child: RepaintBoundary(
                    child: Semantics(
                      label: 'اضغط على ${shelf.current.name}',
                      child: CustomPaint(size: size, painter: SquishyPainter(shelf.current, _warp, repaint: _frame)),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );

  Widget _bottom() {
    final ready = shelf.canOpen;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
      child: Row(children: [
        Expanded(
          flex: 3,
          child: Material(
            color: ready ? const Color(0xFFC4472A) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              key: const Key('box'),
              borderRadius: BorderRadius.circular(20),
              onTap: ready ? _openBox : null,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 11, 16, 13),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(shelf.complete ? Icons.emoji_events_rounded : Icons.card_giftcard_rounded, size: 21, color: ready ? Colors.white : ink),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                            shelf.complete
                                ? 'جمّعت الرف كله!'
                                : ready
                                    ? 'افتح علبة المفاجأة'
                                    : 'باقي ${shelf.price - shelf.points} عصرة على العلبة',
                            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: ready ? Colors.white : ink)),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: shelf.complete ? 1 : min(1, shelf.points / shelf.price),
                      minHeight: 9,
                      color: ready ? const Color(0xFFFFD27A) : const Color(0xFFC4472A),
                      backgroundColor: ready ? const Color(0x55FFFFFF) : const Color(0xFFF3DFCF),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: Material(
            color: ink,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              key: const Key('shelf'),
              borderRadius: BorderRadius.circular(20),
              onTap: _openShelf,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Column(children: [
                  const Text('الرف', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
                  Text('${shelf.owned.length} من ${Shelf.all.length}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFFFFD9B8))),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
