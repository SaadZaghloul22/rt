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

/// What the page asks the phone to do.
class PageRequest {
  final String? share;
  final Uint8List? image;
  final bool win;
  const PageRequest({this.share, this.image, this.win = false});

  static PageRequest? parse(String raw) {
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return null;
      final share = m['share'], img = m['img'];
      return PageRequest(
        share: share is String && share.isNotEmpty ? share : null,
        image: img is String && img.isNotEmpty ? base64Decode(img) : null,
        win: m['win'] != null,
      );
    } on FormatException {
      return null;
    }
  }
}
