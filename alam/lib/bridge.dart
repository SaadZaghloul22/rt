import 'dart:convert';
import 'dart:typed_data';

/// Address of the live game. The page inside the app uses it for the connection and for invite links.
const site = 'https://dontdrop.acc-zaghloulsaad.workers.dev';

final _code = RegExp(r'^([a-z]{2}|[a-h]{2}[a-z0-9]{4})$');

/// The team in an invite link (`?g=ab12cd` for a group, `?c=eg` for a country), or null.
String? teamOf(Uri? link) {
  if (link == null || link.host != Uri.parse(site).host) return null;
  final v = link.queryParameters['g'] ?? link.queryParameters['c'];
  return v != null && _code.hasMatch(v) ? v : null;
}

/// The page's own address, so its links and saved choices work as they do on the web.
String baseUrl(String? team) => team == null ? '$site/' : '$site/?${team.length == 2 ? 'c' : 'g'}=$team';

/// Keeps the page clear of the status bar and the navigation bar.
String withInsets(String html, double top, double bottom) =>
    html.replaceFirst('</head>', '<style>:root{--t:${top.round()}px;--b:${bottom.round()}px}</style></head>');

/// The daily reminder of the flag hour, as the page asks for it.
class Remind {
  final bool on;
  final bool ask;
  final int hour;
  final int minute;
  final String title;
  final String body;
  const Remind({required this.on, this.ask = false, this.hour = 21, this.minute = 0, this.title = '', this.body = ''});

  static Remind? of(Object? m) {
    if (m is! Map) return null;
    if (m['on'] != 1) return const Remind(on: false);
    final h = m['h'], n = m['m'], title = m['title'], body = m['body'];
    if (h is! int || h < 0 || h > 23 || n is! int || n < 0 || n > 59 || title is! String || body is! String) return null;
    return Remind(on: true, ask: m['ask'] == 1, hour: h, minute: n, title: title, body: body);
  }
}

/// What the page asks the phone to do.
class PageRequest {
  final String? share;
  final Uint8List? file;
  final String name;
  final String mime;
  final bool win;
  final Remind? remind;
  const PageRequest({this.share, this.file, this.name = 'flag.jpg', this.mime = 'image/jpeg', this.win = false, this.remind});

  static PageRequest? parse(String raw) {
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return null;
      final share = m['share'], img = m['img'], file = m['file'], mime = m['mime'], name = m['name'];
      final video = file is String && file.isNotEmpty;
      return PageRequest(
        share: share is String && share.isNotEmpty ? share : null,
        file: video ? base64Decode(file) : (img is String && img.isNotEmpty ? base64Decode(img) : null),
        name: !video ? 'flag.jpg' : (name is String && RegExp(r'^[a-z-]+\.(mp4|webm)$').hasMatch(name) ? name : 'dont-drop-it.mp4'),
        mime: !video ? 'image/jpeg' : (mime == 'video/webm' ? 'video/webm' : 'video/mp4'),
        win: m['win'] != null,
        remind: Remind.of(m['remind']),
      );
    } on FormatException {
      return null;
    }
  }
}
