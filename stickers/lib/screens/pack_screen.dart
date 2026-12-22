import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/packs.dart';
import 'add.dart';

class PackScreen extends StatefulWidget {
  final StickerPack pack;
  final StickerBridge bridge;
  const PackScreen({super.key, required this.pack, required this.bridge});

  @override
  State<PackScreen> createState() => _PackScreenState();
}

class _PackScreenState extends State<PackScreen> {
  bool _added = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final a = (await widget.bridge.addedIn(widget.pack.id)).isNotEmpty;
    if (mounted) setState(() => _added = a);
  }

  /// Sends one sticker as a picture, for apps that have no sticker packs.
  Future<void> _share(String file) async {
    try {
      final bytes = widget.pack.custom ? await File(file).readAsBytes() : (await rootBundle.load(file)).buffer.asUint8List();
      await SharePlus.instance.share(ShareParams(files: [XFile.fromData(bytes, mimeType: 'image/webp')], fileNameOverrides: ['sticker.webp']));
    } catch (e) {
      debugPrint('share: $e');
    }
  }

  void _preview(String file) => showDialog<void>(
        context: context,
        builder: (c) => Dialog(
          backgroundColor: paper,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: StickerImage(pack: widget.pack, file: file, size: 280)),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                TextButton.icon(
                  key: const Key('share-one'),
                  onPressed: () => _share(file),
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('ابعته كصورة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ]),
            ]),
          ),
        ),
      );

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تمسح الباقة دي؟'),
        content: const Text('هتتمسح من التطبيق. لو ضفتها لواتساب، امسحها من هناك كمان.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('خلّيها')),
          TextButton(key: const Key('confirm-delete'), onPressed: () => Navigator.of(c).pop(true), child: const Text('امسح')),
        ],
      ),
    );
    if (yes != true) return;
    await widget.bridge.delete(widget.pack.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: paper,
        appBar: AppBar(
          backgroundColor: paper,
          title: Text(widget.pack.name),
          actions: [
            if (widget.pack.custom) IconButton(key: const Key('delete'), tooltip: 'امسح الباقة', onPressed: _delete, icon: const Icon(Icons.delete_outline_rounded)),
          ],
        ),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 140, crossAxisSpacing: 10, mainAxisSpacing: 10),
                itemCount: widget.pack.files.length,
                itemBuilder: (_, i) => Material(
                  color: const Color(0xFFD9E8D0),
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    key: Key('sticker-$i'),
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _preview(widget.pack.files[i]),
                    child: Padding(padding: const EdgeInsets.all(8), child: StickerImage(pack: widget.pack, file: widget.pack.files[i])),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: SizedBox(
                width: double.infinity,
                child: AddButton(
                  key: const Key('add'),
                  added: _added,
                  onTap: () async {
                    await addToWhatsApp(context, widget.bridge, widget.pack);
                    await _refresh();
                  },
                ),
              ),
            ),
          ]),
        ),
      );
}
