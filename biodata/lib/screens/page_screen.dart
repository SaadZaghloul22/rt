import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

import '../art/paper.dart';
import '../data/bio.dart';
import '../data/words.dart';
import '../services/export.dart';
import 'home_screen.dart';

/// The finished page: pick a design, then send it.
class PageScreen extends StatefulWidget {
  final Desk desk;
  final Bio bio;
  const PageScreen({super.key, required this.desk, required this.bio});

  @override
  State<PageScreen> createState() => _PageScreenState();
}

class _PageScreenState extends State<PageScreen> {
  final _page = GlobalKey();
  bool _busy = false;

  Bio get bio => widget.bio;

  Future<void> _run(Future<bool> Function(Uint8List jpg) then, {String? ok}) async {
    if (_busy) return;
    final fail = context.t('fail');
    final messenger = ScaffoldMessenger.of(context);
    void tell(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
    setState(() => _busy = true);
    try {
      final jpg = await pagePicture(_page);
      final done = jpg != null && await then(jpg);
      if (!done) {
        tell(fail);
      } else if (ok != null) {
        tell(ok);
      }
    } catch (e) {
      debugPrint('export: $e');
      tell(fail);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _share(Uint8List bytes, String type, String ending) async {
    await SharePlus.instance.share(ShareParams(files: [XFile.fromData(bytes, mimeType: type)], fileNameOverrides: ['${fileName(bio['name'])}.$ending']));
    return true;
  }

  Future<bool> _save(Uint8List jpg) async {
    await Gal.putImageBytes(jpg, name: 'biodata_${DateTime.now().millisecondsSinceEpoch}');
    return true;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFE4E0D5),
        appBar: AppBar(
          backgroundColor: Pal.green,
          foregroundColor: Colors.white,
          titleTextStyle: const TextStyle(fontFamily: 'Cairo', fontFamilyFallback: ['ShotDevanagari', 'ShotBengali'], fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white),
          title: Text(bio['name'].isEmpty ? context.t('page') : bio['name']),
          actions: [
            IconButton(key: const Key('save'), tooltip: context.t('save'), onPressed: _busy ? null : () => _run(_save, ok: context.t('savedOk')), icon: const Icon(Icons.download_rounded)),
          ],
        ),
        body: Column(children: [
          Expanded(
            child: InteractiveViewer(
              maxScale: 4,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: AspectRatio(
                    aspectRatio: Paper.size.aspectRatio,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8))]),
                      child: FittedBox(child: RepaintBoundary(key: _page, child: Paper(key: const Key('paper'), bio: bio, photo: widget.desk.photo(bio)))),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Material(
            color: Colors.white,
            elevation: 10,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            child: Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height < 640 ? 74 : 104,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: designs.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, i) => _DesignChip(
                      key: Key('design-$i'),
                      label: '${context.t('design')} ${i + 1}',
                      bio: bio,
                      index: i,
                      on: bio.design % designs.length == i,
                      onTap: () => setState(() {
                        bio.design = i;
                        if (widget.desk.bios.contains(bio)) widget.desk.save();
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    Expanded(
                      flex: 3,
                      child: FilledButton.icon(
                        key: const Key('pdf'),
                        style: FilledButton.styleFrom(backgroundColor: Pal.green, foregroundColor: Colors.white, minimumSize: const Size(0, 54), padding: const EdgeInsets.symmetric(horizontal: 10)),
                        onPressed: _busy ? null : () => _run((jpg) async => _share(await pagePdf(jpg, bio['name']), 'application/pdf', 'pdf')),
                        icon: _busy ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : const Icon(Icons.picture_as_pdf_rounded),
                        label: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t('pdf'))),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: OutlinedButton(
                        key: const Key('picture'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Pal.green,
                          side: const BorderSide(color: Pal.green, width: 1.4),
                          minimumSize: const Size(0, 54),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: _busy ? null : () => _run((jpg) => _share(jpg, 'image/jpeg', 'jpg')),
                        child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t('picture'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                      ),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ]),
      );
}

class _DesignChip extends StatelessWidget {
  final String label;
  final Bio bio;
  final int index;
  final bool on;
  final VoidCallback onTap;
  const _DesignChip({super.key, required this.label, required this.bio, required this.index, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: AspectRatio(
            aspectRatio: Paper.size.aspectRatio,
            child: Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: on ? Pal.gold : const Color(0xFFDDD8CB), width: on ? 3 : 1)),
              clipBehavior: Clip.antiAlias,
              child: ExcludeSemantics(child: FittedBox(child: RepaintBoundary(child: Paper(bio: sample(bio.lang, design: index))))),
            ),
          ),
        ),
      );
}
