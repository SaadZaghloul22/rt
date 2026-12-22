import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../art/henna.dart';
import '../art/painter.dart';
import '../data/look.dart';
import '../data/words.dart';
import '../kit/kit.dart';
import 'common.dart';
import 'home_screen.dart';

/// Lays a design over a photo of the user's own hand.
class TryScreen extends StatefulWidget {
  final Look look;

  /// A photo to start with, for tests.
  final Uint8List? photo;
  const TryScreen({super.key, required this.look, this.photo});

  @override
  State<TryScreen> createState() => _TryScreenState();
}

class _TryScreenState extends State<TryScreen> {
  final _card = GlobalKey();
  final _picker = ImagePicker();
  final _dice = Random();
  late Look _look = widget.look.copyWith(body: 'motif');
  late Uint8List? _photo = widget.photo;
  double _strength = .86;
  Offset _spot = Offset.zero;
  double _size = .7, _turn = 0;
  double _size0 = 1, _turn0 = 0;

  @override
  void initState() {
    super.initState();
    if (_photo == null) _recover();
  }

  /// Android may close the app while the camera is open; the photo is handed over on the next start.
  Future<void> _recover() async {
    try {
      final file = (await _picker.retrieveLostData()).file;
      if (file != null) {
        final bytes = await file.readAsBytes();
        if (mounted) setState(() => _photo = bytes);
      }
    } catch (_) {
      // Nothing to recover.
    }
  }

  Future<void> _take(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 92);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (mounted) setState(() => _photo = bytes);
    } catch (e) {
      debugPrint('photo: $e');
      if (mounted) say(context, context.t('photoFail'));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _photo == null ? Pal.cream : const Color(0xFF1C1311),
        appBar: AppBar(
          backgroundColor: Pal.wine,
          foregroundColor: Pal.pale,
          titleTextStyle: const TextStyle(fontFamily: 'Cairo', fontFamilyFallback: ['ShotDevanagari', 'ShotBengali'], fontSize: 19, fontWeight: FontWeight.w800, color: Pal.pale),
          title: Text(context.t('try')),
          actions: [
            if (_photo != null)
              IconButton(
                key: const Key('try-share'),
                tooltip: context.t('share'),
                onPressed: () => shareCard(_card, '${context.t('shareText')}\n${Kit.of(context).storeUrl}', file: 'henna.png'),
                icon: const Icon(Icons.share_rounded),
              ),
          ],
        ),
        body: _photo == null ? _start() : _stage(),
      );

  Widget _start() => LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                SizedBox(height: 260, child: CustomPaint(size: Size.infinite, painter: HennaPainter(widget.look.copyWith(body: 'hand')))),
                const SizedBox(height: 24),
                FilledButton.icon(
                  key: const Key('try-camera'),
                  style: FilledButton.styleFrom(backgroundColor: Pal.wine, foregroundColor: Pal.pale, minimumSize: const Size.fromHeight(56)),
                  onPressed: () => _take(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_rounded),
                  label: Text(context.t('camera')),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const Key('try-gallery'),
                  style: OutlinedButton.styleFrom(foregroundColor: Pal.wine, side: const BorderSide(color: Pal.wine, width: 1.4), minimumSize: const Size.fromHeight(54), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: () => _take(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_rounded),
                  label: Text(context.t('gallery'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 16),
                Text(context.t('photoNote'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, height: 1.5, color: Color(0xFF6B5344))),
              ]),
            ),
          ),
        ),
      );

  Widget _stage() => Column(children: [
        Expanded(
          child: LayoutBuilder(builder: (context, c) {
            return GestureDetector(
              key: const Key('try-stage'),
              onScaleStart: (_) {
                _size0 = _size;
                _turn0 = _turn;
              },
              onScaleUpdate: (d) => setState(() {
                _spot += d.focalPointDelta;
                _size = (_size0 * d.scale).clamp(.15, 4);
                _turn = _turn0 + d.rotation;
              }),
              child: Center(
                child: RepaintBoundary(
                  key: _card,
                  child: Stack(alignment: Alignment.center, children: [
                    Image.memory(_photo!, fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, _, _) => Text(context.t('photoFail'), style: const TextStyle(color: Colors.white))),
                    Positioned.fill(
                      child: ClipRect(
                        child: CustomPaint(painter: _OverPhoto(_look, _spot, _size, _turn, _strength)),
                      ),
                    ),
                  ]),
                ),
              ),
            );
          }),
        ),
        Material(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(children: [
              Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text(context.t('tryHint'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, height: 1.45))),
              const SizedBox(height: 8),
              Choices(group: 'over', ids: styles, chosen: _look.style, onPick: (s) => setState(() => _look = _look.copyWith(style: s))),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Row(children: [
                  Swatches(group: 'ink', colors: inks, chosen: _look.ink, onPick: (i) => setState(() => _look = _look.copyWith(ink: i))),
                  Expanded(
                    child: Slider(value: _strength, min: .3, label: context.t('strength'), semanticFormatterCallback: (v) => '${(v * 100).round()}%', onChanged: (v) => setState(() => _strength = v)),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('try-new'),
                      style: FilledButton.styleFrom(backgroundColor: Pal.wine, foregroundColor: Pal.pale),
                      onPressed: () => setState(() => _look = _look.copyWith(seed: _dice.nextInt(900000) + 1000000)),
                      icon: const Icon(Icons.auto_awesome_rounded),
                      label: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t('new'))),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.outlined(key: const Key('try-other'), tooltip: context.t('gallery'), onPressed: () => _take(ImageSource.gallery), icon: const Icon(Icons.photo_library_rounded)),
                ]),
              ),
            ]),
          ),
        ),
      ]);
}

class _OverPhoto extends CustomPainter {
  final Look look;
  final Offset spot;
  final double size, turn, strength;
  _OverPhoto(this.look, this.spot, this.size, this.turn, this.strength);

  @override
  void paint(Canvas canvas, Size area) {
    canvas.save();
    canvas.translate(area.width / 2 + spot.dx, area.height / 2 + spot.dy);
    canvas.rotate(turn);
    canvas.scale(size);
    canvas.translate(-area.width / 2, -area.height / 2);
    paintHenna(canvas, area, penFor(look), look, ground: Ground.none, strength: strength);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OverPhoto old) => old.look != look || old.spot != spot || old.size != size || old.turn != turn || old.strength != strength;
}
