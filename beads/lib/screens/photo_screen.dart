import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../data/beads.dart';
import '../data/pattern.dart';
import '../data/words.dart';
import '../services/convert.dart';
import '../widgets/grid.dart';
import 'edit_screen.dart';
import 'home_screen.dart';

const _sizes = [(1, 1), (2, 1), (1, 2), (2, 2), (3, 2), (2, 3), (3, 3), (4, 3), (3, 4), (4, 4)];

/// Frames a photo and shows at once how it looks in beads.
class PhotoScreen extends StatefulWidget {
  final Box box;
  final Photo photo;
  const PhotoScreen({super.key, required this.box, required this.photo});

  @override
  State<PhotoScreen> createState() => _PhotoScreenState();
}

class _PhotoScreenState extends State<PhotoScreen> {
  int _boards = 0;
  int _colours = 16;
  double _contrast = 1.12;
  bool _soft = false, _crisp = false, _cut = false;

  /// Middle of the frame in the photo, and how many photo pixels it is wide.
  late Offset _middle = Offset(photo.width / 2, photo.height / 2);
  late double _wide = _largest;
  double _wide0 = 1;
  bool _moving = false;
  Pattern? _pattern;
  Timer? _later;

  Photo get photo => widget.photo;
  int get w => _sizes[_boards].$1 * peg;
  int get h => _sizes[_boards].$2 * peg;

  /// The widest frame that still lies inside the photo.
  double get _largest => min(photo.width.toDouble(), photo.height * w / h);

  Rect get _crop => Rect.fromCenter(center: _middle, width: _wide, height: _wide * h / w);

  @override
  void initState() {
    super.initState();
    _make();
  }

  @override
  void dispose() {
    _later?.cancel();
    super.dispose();
  }

  void _make() => _pattern = convert(photo, _crop, widget.box.brand, Options(w: w, h: h, colours: _colours, contrast: _contrast, soft: _soft, crisp: _crisp, cut: _cut));

  /// Converts once the finger rests, so sliders stay smooth.
  void _soon() {
    _later?.cancel();
    _later = Timer(const Duration(milliseconds: 90), () {
      if (mounted) {
        setState(() {
          _moving = false;
          _make();
        });
      }
    });
  }

  void _keepInside() {
    // Up to half a frame may hang over the edge; those pegs stay empty.
    _wide = _wide.clamp(max(24.0, w * 1.0), max(photo.width, photo.height * w / h) * 1.15);
    _middle = Offset(_middle.dx.clamp(0, photo.width.toDouble()), _middle.dy.clamp(0, photo.height.toDouble()));
  }

  void _resize(int boards) => setState(() {
        _boards = boards;
        _wide = _largest;
        _middle = Offset(photo.width / 2, photo.height / 2);
        _make();
      });

  void _finish() {
    final p = _pattern;
    if (p == null) return;
    widget.box.save(p);
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => EditScreen(box: widget.box, pattern: p)));
  }

  @override
  Widget build(BuildContext context) {
    final tall = MediaQuery.sizeOf(context).height;
    return Scaffold(
      backgroundColor: Pal.ground,
      appBar: AppBar(
        backgroundColor: Pal.blue,
        foregroundColor: Colors.white,
        titleTextStyle: const TextStyle(fontFamily: 'Cairo', fontFamilyFallback: ['ShotJapanese'], fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white),
        title: Text(context.t('make')),
      ),
      body: Column(children: [
        SizedBox(
          height: tall * .4,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Center(
              child: AspectRatio(
                aspectRatio: w / h,
                child: LayoutBuilder(
                  builder: (context, c) => GestureDetector(
                    key: const Key('frame'),
                    onScaleStart: (_) => setState(() {
                      _wide0 = _wide;
                      _moving = true;
                    }),
                    onScaleUpdate: (d) => setState(() {
                      _wide = _wide0 / d.scale;
                      _middle -= d.focalPointDelta * (_wide / c.maxWidth);
                      _keepInside();
                    }),
                    onScaleEnd: (_) => _soon(),
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: boardColor, borderRadius: BorderRadius.circular(10), boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 14, offset: Offset(0, 5))]),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: _moving || _pattern == null
                            ? CustomPaint(size: Size.infinite, painter: _PhotoPainter(photo, _crop))
                            : PatternView(key: const Key('preview'), pattern: _pattern!, brand: widget.box.brand, pegs: true),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Text(context.t('frame'), style: const TextStyle(fontSize: 13.5, color: Color(0xFF56607C))),
        const SizedBox(height: 6),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
            _panel([
              Text(context.t('boards'), style: _head),
              const SizedBox(height: 6),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _sizes.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => ChoiceChip(
                    key: Key('size-$i'),
                    label: Text('${_sizes[i].$1} × ${_sizes[i].$2}', textDirection: TextDirection.ltr),
                    selected: i == _boards,
                    showCheckmark: false,
                    selectedColor: Pal.sun,
                    labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Pal.deep),
                    onSelected: (_) => _resize(i),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(context.tn('colours', _colours), style: _head),
              Slider(
                key: const Key('colours'),
                value: _colours.toDouble(),
                min: 2,
                max: 48,
                divisions: 46,
                onChanged: (v) {
                  setState(() => _colours = v.round());
                  _soon();
                },
              ),
              Text(context.t('contrast'), style: _head),
              Slider(
                key: const Key('contrast'),
                value: _contrast,
                min: .8,
                max: 1.7,
                onChanged: (v) {
                  setState(() => _contrast = v);
                  _soon();
                },
              ),
              BrandPicker(box: widget.box, onChanged: () => setState(_make)),
            ]),
            _panel([
              _toggle('cut', _cut, (v) => _cut = v),
              _toggle('crisp', _crisp, (v) => _crisp = v),
              _toggle('soft', _soft, (v) => _soft = v),
            ]),
          ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: FilledButton.icon(
              key: const Key('make'),
              style: FilledButton.styleFrom(backgroundColor: Pal.coral, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(54)),
              onPressed: _finish,
              icon: const Icon(Icons.grid_on_rounded),
              label: Text(context.t('make')),
            ),
          ),
        ),
      ]),
    );
  }

  static const _head = TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: Pal.deep);

  Widget _panel(List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          child: Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
        ),
      );

  Widget _toggle(String key, bool value, void Function(bool) set) => SwitchListTile(
        key: Key(key),
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(context.t(key), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Pal.deep)),
        value: value,
        onChanged: (v) => setState(() {
          set(v);
          _make();
        }),
      );
}

/// Lets the user say which beads they own.
class BrandPicker extends StatelessWidget {
  final Box box;
  final VoidCallback onChanged;
  const BrandPicker({super.key, required this.box, required this.onChanged});

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        key: const Key('brand'),
        initialValue: box.brand.id,
        isExpanded: true,
        decoration: InputDecoration(labelText: context.t('beads'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
        items: [for (final b in box.brands) DropdownMenuItem(value: b.id, child: Text(b.name, textDirection: TextDirection.ltr))],
        onChanged: (id) {
          if (id == null) return;
          box.brand = box.brandOf(id);
          onChanged();
        },
      );
}

class _PhotoPainter extends CustomPainter {
  final Photo photo;
  final Rect crop;
  _PhotoPainter(this.photo, this.crop);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / crop.width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(k);
    canvas.translate(-crop.left, -crop.top);
    canvas.drawImage(photo.image, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PhotoPainter old) => old.crop != crop || old.photo != photo;
}
