import 'dart:convert';
import 'dart:typed_data';

/// What the page asks the phone to do.
class PageRequest {
  final bool camera;
  final bool settings;
  final bool win;
  final String? share;
  final Uint8List? file;
  final String name;
  final String mime;
  const PageRequest({this.camera = false, this.settings = false, this.win = false, this.share, this.file, this.name = 'stone-face.mp4', this.mime = 'video/mp4'});

  static PageRequest? parse(String raw) {
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return null;
      final share = m['share'], file = m['file'], name = m['name'], mime = m['mime'];
      return PageRequest(
        camera: m['camera'] != null,
        settings: m['settings'] != null,
        win: m['win'] != null,
        share: share is String && share.isNotEmpty ? share : null,
        file: file is String && file.isNotEmpty ? base64Decode(file) : null,
        name: name is String && RegExp(r'^[a-z-]+\.(mp4|webm)$').hasMatch(name) ? name : 'stone-face.mp4',
        mime: mime == 'video/webm' ? 'video/webm' : 'video/mp4',
      );
    } on FormatException {
      return null;
    }
  }
}

/// Keeps the page clear of the status bar and the navigation bar.
String insetsScript(double top, double bottom) =>
    "document.documentElement.style.setProperty('--t','${top.round()}px');document.documentElement.style.setProperty('--b','${bottom.round()}px');window.dispatchEvent(new Event('resize'));";
