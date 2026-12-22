import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'designs.dart';

@immutable
class StickerPack {
  final String id;
  final String name;

  /// Asset paths, or file paths when [custom].
  final List<String> files;
  final bool custom;
  const StickerPack(this.id, this.name, this.files, {this.custom = false});
}

Future<List<StickerPack>> loadPacks() async {
  final list = jsonDecode(await rootBundle.loadString('assets/stickers/packs.json')) as List<dynamic>;
  return [
    for (final p in list.cast<Map<String, dynamic>>())
      StickerPack(p['id'] as String, p['name'] as String, [
        for (final s in (p['stickers'] as List<dynamic>).cast<Map<String, dynamic>>()) 'assets/stickers/${p['id']}/${s['file']}',
      ]),
  ];
}

/// The Android side: WhatsApp's "add pack" screen and the packs made on this phone.
class StickerBridge {
  static const _channel = MethodChannel('stickers');

  Future<List<String>> targets() async => await _list('targets');
  Future<List<String>> addedIn(String id) async => await _list('added', id);

  Future<List<String>> _list(String method, [Object? args]) async {
    try {
      return await _channel.invokeListMethod<String>(method, args) ?? const [];
    } catch (e) {
      debugPrint('$method: $e');
      return const [];
    }
  }

  /// "added", "cancelled", "busy", "missing" or "error: ...".
  Future<String> add(StickerPack pack, String target) async {
    try {
      return await _channel.invokeMethod<String>('add', {'id': pack.id, 'name': pack.name, 'target': target}) ?? 'cancelled';
    } catch (e) {
      return 'error: $e';
    }
  }

  Future<List<StickerPack>> custom() async {
    try {
      final list = await _channel.invokeListMethod<Map<dynamic, dynamic>>('custom') ?? const [];
      return [
        for (final p in list) StickerPack(p['id'] as String, p['name'] as String, (p['files'] as List<dynamic>).cast<String>(), custom: true),
      ];
    } catch (e) {
      debugPrint('custom: $e');
      return const [];
    }
  }

  /// Draws every design with [name] and saves them as one pack.
  Future<bool> make(String name) async {
    final images = <Uint8List>[];
    for (final d in designs) {
      images.add(await d.png(name));
    }
    try {
      return await _channel.invokeMethod<bool>('save', {
            'id': 'name_${DateTime.now().millisecondsSinceEpoch}',
            'name': 'ملصقات $name',
            'images': images,
            'emojis': [for (final d in designs) d.emojis],
          }) ??
          false;
    } catch (e) {
      debugPrint('save: $e');
      return false;
    }
  }

  Future<void> delete(String id) async {
    try {
      await _channel.invokeMethod<bool>('delete', id);
    } catch (e) {
      debugPrint('delete: $e');
    }
  }
}
