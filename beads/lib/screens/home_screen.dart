import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/beads.dart';
import '../data/pattern.dart';
import '../data/words.dart';
import '../kit/kit.dart';
import '../services/convert.dart';
import '../services/store_prompts.dart';
import '../widgets/grid.dart';
import 'edit_screen.dart';
import 'photo_screen.dart';
import 'word_screen.dart';

class Pal {
  static const blue = Color(0xFF22306B);
  static const deep = Color(0xFF161F48);
  static const coral = Color(0xFFFF6B5E);
  static const sun = Color(0xFFFFC83D);
  static const mint = Color(0xFF3CC8A0);
  static const ground = Color(0xFFEEF1F7);
}

class HomeScreen extends StatefulWidget {
  final Box box;
  const HomeScreen({super.key, required this.box});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _picker = ImagePicker();
  Box get box => widget.box;

  @override
  void initState() {
    super.initState();
    _recover();
  }

  /// Android may close the app while the camera is open; the photo is handed over on the next start.
  Future<void> _recover() async {
    try {
      final file = (await _picker.retrieveLostData()).file;
      if (file != null) await _use(await file.readAsBytes());
    } catch (_) {
      // Nothing to recover.
    }
  }

  Future<void> _take(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, maxWidth: 1600, maxHeight: 1600);
      if (file != null) await _use(await file.readAsBytes());
    } catch (e) {
      debugPrint('photo: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('photoFail')), behavior: SnackBarBehavior.floating));
    }
  }

  Future<void> _use(Uint8List bytes) async {
    final photo = await Photo.open(bytes);
    if (mounted) await _go(PhotoScreen(box: box, photo: photo));
  }

  Future<void> _go(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    StorePrompts.success();
  }

  Pattern _own(Pattern p, String title) => Pattern(id: Pattern.freshId(), title: title, w: p.w, h: p.h, brand: p.brand, cells: p.cells);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Pal.ground,
        body: ListenableBuilder(
          listenable: box,
          builder: (context, _) => CustomScrollView(slivers: [
            SliverToBoxAdapter(child: _top(context)),
            const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: RateCard())),
            if (box.mine.isNotEmpty) ...[
              _heading(context.t('mine')),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 150,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    itemCount: box.mine.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) => _tile(Key('mine-$i'), box.mine[i], () => _go(EditScreen(box: box, pattern: box.mine[i])), width: 140),
                  ),
                ),
              ),
            ],
            _heading(context.t('ready')),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(18, 0, 18, 24 + MediaQuery.paddingOf(context).bottom),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 134, mainAxisExtent: 146, crossAxisSpacing: 12, mainAxisSpacing: 12),
                itemCount: box.ready.length,
                itemBuilder: (context, i) {
                  final r = box.ready[i];
                  final label = context.t('p_${r.id}');
                  return _tile(Key('ready-${r.id}'), r.on(box.brand), () => _go(EditScreen(box: box, pattern: _own(r.on(box.brand), label))), label: label);
                },
              ),
            ),
          ]),
        ),
      );

  Widget _heading(String text) => SliverToBoxAdapter(
        child: Padding(padding: const EdgeInsets.fromLTRB(22, 22, 22, 12), child: Text(text, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Pal.deep))),
      );

  Widget _tile(Key key, Pattern p, VoidCallback onTap, {String? label, double? width}) => SizedBox(
        width: width,
        child: Material(
          key: key,
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(children: [
              Expanded(child: Padding(padding: const EdgeInsets.all(9), child: Center(child: PatternView(pattern: p, brand: box.brandOf(p.brand))))),
              if (label != null)
                Padding(padding: const EdgeInsets.fromLTRB(6, 0, 6, 7), child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Pal.deep))),
            ]),
          ),
        ),
      );

  Widget _top(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(color: Pal.blue, borderRadius: BorderRadius.vertical(bottom: Radius.circular(34))),
        child: CustomPaint(
          painter: const _Pegs(),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(20, MediaQuery.paddingOf(context).top + 6, 8, 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(context.t('app'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, height: 1.6, fontWeight: FontWeight.w800, color: Colors.white))),
                IconButton(
                  key: const Key('settings'),
                  tooltip: MaterialLocalizations.of(context).showMenuTooltip,
                  onPressed: () => showKitSettings(context, about: context.t('about')),
                  icon: const Icon(Icons.settings_rounded, color: Colors.white),
                ),
              ]),
              Text(context.t('line'), style: const TextStyle(fontSize: 16.5, height: 1.5, color: Color(0xFFCAD3F2))),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  FilledButton.icon(
                    key: const Key('photo'),
                    style: FilledButton.styleFrom(backgroundColor: Pal.coral, foregroundColor: Colors.white, minimumSize: const Size(0, 58)),
                    onPressed: () => _take(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_rounded),
                    label: Text(context.t('fromPhoto')),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    _small(const Key('camera'), Icons.photo_camera_rounded, 'camera', () => _take(ImageSource.camera)),
                    const SizedBox(width: 10),
                    _small(const Key('word'), Icons.text_fields_rounded, 'word', () => _go(WordScreen(box: box))),
                    const SizedBox(width: 10),
                    _small(const Key('blank'), Icons.grid_on_rounded, 'blank', () => _go(EditScreen(box: box, pattern: Pattern(id: Pattern.freshId(), w: peg, h: peg, brand: box.brand.id)))),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      );

  Widget _small(Key key, IconData icon, String word, VoidCallback onTap) => Expanded(
        child: Material(
          key: key,
          color: Colors.white.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              child: Column(children: [
                Icon(icon, color: Pal.sun, size: 26),
                const SizedBox(height: 4),
                SizedBox(
                  height: 38,
                  child: Center(child: Text(context.t(word), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.35, fontWeight: FontWeight.w700, color: Colors.white))),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// Empty pegs with a few loose beads behind the title.
class _Pegs extends CustomPainter {
  const _Pegs();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndCorners(Offset.zero & size, bottomLeft: const Radius.circular(34), bottomRight: const Radius.circular(34)));
    const gap = 17.0;
    const tints = [Pal.coral, Pal.sun, Pal.mint, Color(0xFF7BB4FF)];
    for (var y = 0; y * gap < size.height; y++) {
      for (var x = 0; x * gap < size.width; x++) {
        final at = Offset((x + .5) * gap, (y + .5) * gap);
        final k = (x * 73 + y * 151 + x * y * 31) % 97;
        if (k < 3) {
          canvas.drawCircle(at, gap * .46, Paint()..color = tints[(x + y) % 4].withValues(alpha: .5));
          canvas.drawCircle(at, gap * .17, Paint()..color = Pal.blue);
        } else {
          canvas.drawCircle(at, 1.7, Paint()..color = const Color(0x24FFFFFF));
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Pegs oldDelegate) => false;
}
