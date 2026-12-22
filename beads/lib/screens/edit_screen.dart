import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

import '../data/beads.dart';
import '../data/pattern.dart';
import '../data/words.dart';
import '../kit/kit.dart';
import '../services/export.dart';
import '../widgets/grid.dart';
import 'home_screen.dart';
import 'photo_screen.dart';

enum Tool {
  move(Icons.pan_tool_alt_rounded),
  draw(Icons.edit_rounded),
  erase(Icons.auto_fix_normal_rounded),
  fill(Icons.format_color_fill_rounded),
  pick(Icons.colorize_rounded);

  final IconData icon;
  const Tool(this.icon);
}

/// The board: look closely, change beads, follow colour by colour, print and share.
class EditScreen extends StatefulWidget {
  final Box box;
  final Pattern pattern;
  const EditScreen({super.key, required this.box, required this.pattern});

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  final _view = TransformationController();
  final _undo = <Int16List>[];
  Tool _tool = Tool.move;
  late int _colour = widget.pattern.counts.firstOrNull?.key ?? widget.box.brand.nearestRgb(0xD3302F);
  int? _focus;
  bool _codes = true, _busy = false;
  int _version = 0, _fingers = 0, _last = -1;

  /// A finger is drawing or erasing right now.
  bool _stroke = false;
  ui.Image? _image;
  String _drawn = '';

  Pattern get p => widget.pattern;
  Brand get brand => widget.box.brandOf(p.brand);

  @override
  void dispose() {
    _view.dispose();
    _image?.dispose();
    super.dispose();
  }

  void _changed() {
    _version++;
    if (_focus != null && !p.cells.contains(_focus)) _focus = null;
    widget.box.save(p);
    if (mounted) setState(() {});
  }

  void _remember() {
    _undo.add(Int16List.fromList(p.cells));
    if (_undo.length > 40) _undo.removeAt(0);
  }

  void _back() {
    if (_undo.isEmpty) return;
    p.cells.setAll(0, _undo.removeLast());
    _changed();
  }

  int _cellAt(Offset local, double width) {
    final at = _view.toScene(local);
    final cell = width / p.w;
    final x = (at.dx / cell).floor(), y = (at.dy / cell).floor();
    return x < 0 || y < 0 || x >= p.w || y >= p.h ? -1 : y * p.w + x;
  }

  void _touch(Offset local, double width, {required bool first}) {
    if (_tool == Tool.move || _fingers != 1) return;
    final i = _cellAt(local, width);
    if (i < 0 || (!first && i == _last)) return;
    _last = i;
    final x = i % p.w, y = i ~/ p.w;
    switch (_tool) {
      case Tool.pick:
        if (p.cells[i] >= 0) {
          setState(() {
            _colour = p.cells[i];
            _tool = Tool.draw;
          });
        }
      case Tool.fill:
        if (!first) return;
        _remember();
        if (p.pour(x, y, _colour)) {
          _changed();
        } else {
          _undo.removeLast();
        }
      case Tool.draw || Tool.erase:
        final to = _tool == Tool.draw ? _colour : -1;
        if (first) {
          _remember();
          _stroke = true;
        }
        if (!_stroke || p.cells[i] == to) return;
        p.cells[i] = to;
        setState(() => _version++);
      case Tool.move:
        break;
    }
  }

  ui.Image _picture() {
    final now = '$_version $_focus ${p.brand}';
    if (_image == null || now != _drawn) {
      _drawn = now;
      _image?.dispose();
      _image = beadImage(p, brand, (1900 / max(p.w, p.h)).clamp(14, 40).toDouble(), focus: _focus);
    }
    return _image!;
  }

  Future<void> _export(Future<void> Function() then, {String? ok}) async {
    if (_busy) return;
    final fail = context.t('fail');
    final messenger = ScaffoldMessenger.of(context);
    void tell(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
    setState(() => _busy = true);
    try {
      await then();
      if (ok != null) tell(ok);
    } catch (e) {
      debugPrint('export: $e');
      tell(fail);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() {
    final text = '${context.t('shareText')}\n${Kit.of(context).storeUrl}';
    return _export(() async => sharePng(await beadPng(p, brand), text, file: 'beads.png'));
  }

  Future<void> _pdf() {
    final table = words[Lang.of(context)]!;
    return _export(() async {
      final pdf = await beadPdf(p, brand, table, title: p.title.isEmpty ? 'Beads' : p.title);
      await SharePlus.instance.share(ShareParams(files: [XFile.fromData(pdf, mimeType: 'application/pdf')], fileNameOverrides: ['bead-pattern.pdf']));
    });
  }

  Future<void> _save() => _export(() async => Gal.putImageBytes(await beadPng(p, brand), name: 'beads_${p.id}'), ok: context.t('savedOk'));

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        content: Text(context.t('deleteAsk'), style: const TextStyle(fontSize: 17)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(context.t('cancel'))),
          TextButton(key: const Key('delete-yes'), onPressed: () => Navigator.pop(dialog, true), child: Text(context.t('delete'), style: const TextStyle(color: Color(0xFFB3261E)))),
        ],
      ),
    );
    if (!(yes ?? false) || !mounted) return;
    widget.box.delete(p);
    Navigator.of(context).pop();
  }

  Future<void> _palette() async {
    final c = await showModalBottomSheet<int>(context: context, showDragHandle: true, isScrollControlled: true, builder: (_) => _Palette(brand: brand, chosen: _colour));
    if (c != null) {
      setState(() {
        _colour = c;
        if (_tool == Tool.move || _tool == Tool.erase || _tool == Tool.pick) _tool = Tool.draw;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Pal.ground,
        appBar: AppBar(
          backgroundColor: Pal.blue,
          foregroundColor: Colors.white,
          titleTextStyle: const TextStyle(fontFamily: 'Cairo', fontFamilyFallback: ['ShotJapanese'], fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white),
          title: Text(p.title.isEmpty ? context.tn('count', p.total) : p.title),
          actions: [
            IconButton(key: const Key('undo'), style: IconButton.styleFrom(foregroundColor: Colors.white, disabledForegroundColor: Colors.white38), tooltip: context.t('undo'), onPressed: _undo.isEmpty ? null : _back, icon: const Icon(Icons.undo_rounded)),
            IconButton(key: const Key('share'), tooltip: context.t('share'), onPressed: _busy ? null : _share, icon: const Icon(Icons.share_rounded)),
            PopupMenuButton<String>(
              key: const Key('more'),
              onSelected: (v) => switch (v) {
                'save' => _save(),
                'mirror' => setState(() {
                    _remember();
                    p.flip();
                    _changed();
                  }),
                'codes' => setState(() => _codes = !_codes),
                _ => _delete(),
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'save', child: Text(context.t('save'))),
                PopupMenuItem(value: 'mirror', child: Text(context.t('mirror'))),
                CheckedPopupMenuItem(value: 'codes', checked: _codes, child: Text(context.t('codes'))),
                PopupMenuItem(value: 'delete', child: Text(context.t('delete'))),
              ],
            ),
          ],
        ),
        // The board stays outside the scrolling part, so moving and drawing on it never scrolls the page.
        body: Column(children: [
          _board(),
          _tools(),
          Expanded(
            child: CustomScrollView(key: const Key('needs'), slivers: [
              SliverToBoxAdapter(child: _sheetHead()),
              SliverList.builder(itemCount: p.counts.length, itemBuilder: (_, i) => _row(p.counts[i])),
              SliverToBoxAdapter(child: _foot()),
            ]),
          ),
        ]),
      );

  Widget _board() => LayoutBuilder(
        builder: (context, c) {
          final room = Size(c.maxWidth, min(c.maxWidth, MediaQuery.sizeOf(context).height * .44));
          final k = min(room.width / p.w, room.height / p.h);
          final width = p.w * k, height = p.h * k;
          return Container(
            height: room.height,
            color: boardColor,
            alignment: Alignment.center,
            child: SizedBox(
              width: width,
              height: height,
              child: Listener(
                key: const Key('board'),
                onPointerDown: (e) {
                  _fingers++;
                  if (_fingers == 2 && _stroke) {
                    // It was the start of a pinch, not a stroke.
                    _stroke = false;
                    p.cells.setAll(0, _undo.removeLast());
                    setState(() => _version++);
                  }
                  _touch(e.localPosition, width, first: true);
                },
                onPointerMove: (e) => _touch(e.localPosition, width, first: false),
                onPointerUp: (_) => _lift(),
                onPointerCancel: (_) => _lift(),
                child: InteractiveViewer(
                  transformationController: _view,
                  maxScale: 12,
                  panEnabled: _tool == Tool.move,
                  clipBehavior: Clip.none,
                  child: SizedBox(
                    width: width,
                    height: height,
                    child: CustomPaint(
                      foregroundPainter: _BoardLines(p),
                      child: Stack(fit: StackFit.expand, children: [
                        RawImage(image: _picture(), fit: BoxFit.fill, filterQuality: FilterQuality.medium),
                        if (_codes) CustomPaint(painter: CodesPainter(p, brand, _view, _focus, _version)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );

  void _lift() {
    _fingers = max(0, _fingers - 1);
    _last = -1;
    if (_fingers > 0 || !_stroke) return;
    _stroke = false;
    // A stroke that changed nothing is not a step to undo.
    if (_undo.isNotEmpty && listEquals(_undo.last, p.cells)) _undo.removeLast();
    _changed();
  }

  Widget _tools() {
    final bead = brand.beads[_colour];
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(children: [
        for (final t in Tool.values)
          Expanded(
            child: IconButton(
              key: Key('tool-${t.name}'),
              tooltip: context.t(t.name),
              isSelected: _tool == t,
              style: IconButton.styleFrom(backgroundColor: _tool == t ? Pal.blue : Colors.transparent, foregroundColor: _tool == t ? Colors.white : Pal.deep, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), minimumSize: const Size(48, 48)),
              onPressed: () => setState(() => _tool = t),
              icon: Icon(t.icon),
            ),
          ),
        const SizedBox(width: 6),
        Semantics(
          button: true,
          label: context.t('more'),
          child: InkWell(
            key: const Key('colour'),
            borderRadius: BorderRadius.circular(26),
            onTap: _palette,
            child: Container(
              width: 50,
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: colorOf(bead), shape: BoxShape.circle, border: Border.all(color: Pal.sun, width: 3.5)),
              child: Text(bead.short, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: onBead(bead))),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _sheetHead() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(context.t('list'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Pal.deep))),
            Text(context.tn('count', p.total), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF56607C))),
          ]),
          const SizedBox(height: 4),
          Text(context.t('follow'), style: const TextStyle(fontSize: 14, height: 1.5, color: Color(0xFF56607C))),
          if (_focus != null) TextButton(key: const Key('all'), onPressed: () => setState(() => _focus = null), child: Text(context.t('all'), style: const TextStyle(fontWeight: FontWeight.w800))),
        ]),
      );

  Widget _row(MapEntry<int, int> e) {
    final b = brand.beads[e.key];
    final on = _focus == e.key, done = p.done.contains(e.key);
    return Material(
      color: on ? const Color(0xFFFFF3D2) : Colors.transparent,
      child: InkWell(
        key: Key('need-${e.key}'),
        onTap: () => setState(() {
          _focus = on ? null : e.key;
          _colour = e.key;
        }),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(18, 5, 8, 5),
          child: Row(children: [
            CustomPaint(size: const Size.square(34), painter: _OneBead(colorOf(b))),
            const SizedBox(width: 12),
            Expanded(
              child: Opacity(
                opacity: done ? .45 : 1,
                child: Text('${b.code}  ${b.name}', textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: Pal.deep)),
              ),
            ),
            const SizedBox(width: 8),
            Text('${e.value}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Pal.deep)),
            Checkbox(
              key: Key('done-${e.key}'),
              value: done,
              onChanged: (v) {
                (v ?? false) ? p.done.add(e.key) : p.done.remove(e.key);
                widget.box.save(p);
                setState(() {});
              },
            ),
          ]),
        ),
      ),
    );
  }

  Widget _foot() => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 20 + MediaQuery.paddingOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FilledButton.icon(
            key: const Key('pdf'),
            style: FilledButton.styleFrom(backgroundColor: Pal.coral, foregroundColor: Colors.white),
            onPressed: _busy ? null : _pdf,
            icon: _busy ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : const Icon(Icons.print_rounded),
            label: Text(context.t('pdf')),
          ),
          const SizedBox(height: 10),
          Text(context.t('note'), style: const TextStyle(fontSize: 14, height: 1.5, color: Color(0xFF56607C))),
          const SizedBox(height: 14),
          BrandPicker(
            box: widget.box,
            onChanged: () {
              if (widget.box.brand.id == p.brand) return;
              final old = brand;
              p.rebrand(old, widget.box.brand);
              _undo.clear();
              _focus = null;
              _colour = p.counts.firstOrNull?.key ?? 0;
              _changed();
            },
          ),
        ]),
      );
}

class _BoardLines extends CustomPainter {
  final Pattern p;
  _BoardLines(this.p);

  @override
  void paint(Canvas canvas, Size size) => paintBoards(canvas, p, size.width / p.w);

  @override
  bool shouldRepaint(_BoardLines old) => old.p != p;
}

class _OneBead extends CustomPainter {
  final Color color;
  _OneBead(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = color);
    canvas.drawCircle(c, r, Paint()..color = const Color(0x26000000)..style = PaintingStyle.stroke..strokeWidth = 1);
    canvas.drawCircle(c, r * .36, Paint()..color = const Color(0x4D000000));
  }

  @override
  bool shouldRepaint(_OneBead old) => old.color != color;
}

/// All beads of the brand, from light to dark within each family of colours.
class _Palette extends StatelessWidget {
  final Brand brand;
  final int chosen;
  const _Palette({required this.brand, required this.chosen});

  @override
  Widget build(BuildContext context) {
    final order = List.generate(brand.beads.length, (i) => i);
    int family(Bead b) {
      final a = b.lab[1], c = b.lab[2];
      if (sqrt(a * a + c * c) < 9) return -1;
      return ((atan2(c, a) + pi) / (2 * pi) * 12).floor();
    }

    order.sort((a, b) {
      final x = brand.beads[a], y = brand.beads[b];
      final f = family(x) - family(y);
      return f != 0 ? f : y.lab[0].compareTo(x.lab[0]);
    });
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .6,
        child: GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 62, mainAxisSpacing: 8, crossAxisSpacing: 8),
          itemCount: order.length,
          itemBuilder: (_, i) {
            final b = brand.beads[order[i]];
            return Semantics(
              button: true,
              label: '${b.code} ${b.name}',
              child: InkWell(
                key: Key('bead-${order[i]}'),
                borderRadius: BorderRadius.circular(40),
                onTap: () => Navigator.pop(context, order[i]),
                child: DecoratedBox(
                  decoration: BoxDecoration(color: colorOf(b), shape: BoxShape.circle, border: Border.all(color: order[i] == chosen ? Pal.coral : const Color(0x22000000), width: order[i] == chosen ? 4 : 1)),
                  child: Center(child: ExcludeSemantics(child: Text(b.short, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: onBead(b))))),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
