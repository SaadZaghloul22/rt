import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/shapes.dart';
import '../data/state.dart';
import '../kit/kit.dart';
import '../services/face_reader.dart';
import '../widgets/common.dart';
import '../widgets/portrait.dart';
import 'measure_screen.dart';
import 'result_screen.dart';

class HomeScreen extends StatefulWidget {
  final LookState look;
  final FaceReader reader;
  const HomeScreen({super.key, required this.look, required this.reader});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _picker = ImagePicker();
  bool _busy = false;

  LookState get look => widget.look;

  @override
  void initState() {
    super.initState();
    _recover();
  }

  /// Android may close the app while the camera is open; the photo is handed over on the next start.
  Future<void> _recover() async {
    try {
      final lost = await _picker.retrieveLostData();
      final file = lost.file;
      if (file != null && mounted) await _measure(file.path);
    } catch (_) {
      // Nothing to recover.
    }
  }

  Future<void> _take(ImageSource source) async {
    setState(() => _busy = true);
    try {
      final file = await _picker.pickImage(source: source, maxWidth: 1400, maxHeight: 1400, imageQuality: 92, preferredCameraDevice: CameraDevice.front);
      if (file != null && mounted) await _measure(file.path);
    } catch (e) {
      debugPrint('photo: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('مقدرناش نفتح الكاميرا. جرّب تختار صورة، أو اختار شكل وشك من تحت.'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _measure(String path) async {
    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    final size = Size(image.width.toDouble(), image.height.toDouble());
    image.dispose();
    final found = await widget.reader.read(path, size);
    if (!mounted) return;
    final shape = await Navigator.of(context).push(MaterialPageRoute<FaceShape>(
      builder: (_) => MeasureScreen(photo: MemoryImage(bytes), size: size, found: found, person: look.person),
    ));
    // The photo was only needed for measuring.
    try {
      await File(path).delete();
    } catch (_) {}
    if (shape != null && mounted) await _show(shape);
  }

  Future<void> _show(FaceShape shape) async {
    look.found(shape);
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ResultScreen(look: look)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Shop.cream,
        body: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: look,
            builder: (context, _) => ListView(padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom), children: [
              const Pole(),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 8, 0),
                child: Row(children: [
                  const Expanded(child: Text('قصة لوشك', style: TextStyle(fontSize: 32, height: 1.35, fontWeight: FontWeight.w800, color: Shop.ink))),
                  IconButton(
                    key: const Key('settings'),
                    tooltip: 'الإعدادات',
                    onPressed: () => showKitSettings(context, about: 'الصور بتتحلل على موبايلك ومش بتترفع. الاقتراحات للاستئناس، ورأيك إنت الأهم.'),
                    icon: const Icon(Icons.settings_rounded, color: Shop.ink),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                child: Text(look.person.woman ? 'اعرفي شكل وشك، والقصة والطرحة والنضارة اللي تليق عليكي.' : 'اعرف شكل وشك، والقصة والدقن والنضارة اللي تليق عليك.',
                    style: const TextStyle(fontSize: 16.5, height: 1.5, color: Shop.ink)),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                decoration: BoxDecoration(color: Shop.navy, borderRadius: BorderRadius.circular(28)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SizedBox(
                    height: 236,
                    child: Row(children: [
                      Expanded(child: _demo(look.person.woman ? 'curtain' : 'quiff', look.person.woman ? null : 'stubble')),
                      Expanded(child: look.person.woman ? _demo(null, null, scarf: 'loose', glasses: 'cateye') : _demo('sidepart', null, glasses: 'squareg')),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    key: const Key('camera'),
                    style: FilledButton.styleFrom(backgroundColor: Shop.red, foregroundColor: Colors.white, minimumSize: const Size(64, 56)),
                    onPressed: _busy ? null : () => _take(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_rounded),
                    label: const Text('صوّر وشك'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const Key('gallery'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                      minimumSize: const Size(64, 50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    onPressed: _busy ? null : () => _take(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('اختار صورة عندك'),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text('الصورة بتتحلل على موبايلك ومش بتترفع لأي مكان.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: Color(0xFFC9D5E4))),
                  ),
                ]),
              ),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: RateCard(title: 'لقيت قصتك؟')),
              Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 4), child: PersonBar(look: look)),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
                child: Text(look.shape == null ? 'عارف شكل وشك؟ اختاره' : 'شكل وشك: ${look.shape!.label}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Shop.ink)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 108, mainAxisExtent: 136, crossAxisSpacing: 8, mainAxisSpacing: 8),
                  itemCount: FaceShape.values.length,
                  itemBuilder: (_, i) {
                    final s = FaceShape.values[i];
                    return ShapeTile(key: Key('shape-${s.name}'), shape: s, person: look.person, on: s == look.shape, onTap: () => _show(s));
                  },
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _demo(String? hair, String? beard, {String? scarf, String? glasses}) =>
      CustomPaint(size: Size.infinite, painter: Portrait(look.shape ?? FaceShape.oval, look.person, hair: hair, beard: beard, scarf: scarf, glasses: glasses));
}
