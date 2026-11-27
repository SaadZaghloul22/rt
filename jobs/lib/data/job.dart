/// One job listing from a public jobs feed. The app links back to the original
/// posting and names the source, as the feeds' terms ask.
class Job {
  final String id;
  final String title;
  final String company;
  final String location;
  final String url;
  final String source;
  final String sourceUrl;
  final String description;
  final DateTime? posted;
  final List<String> tags;
  final String type;
  final String salary;
  final String logo;

  const Job({
    required this.id,
    required this.title,
    required this.company,
    required this.url,
    required this.source,
    required this.sourceUrl,
    this.location = '',
    this.description = '',
    this.posted,
    this.tags = const [],
    this.type = '',
    this.salary = '',
    this.logo = '',
  });

  String get plainDescription => htmlToText(description);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'company': company,
        'location': location,
        'url': url,
        'source': source,
        'sourceUrl': sourceUrl,
        'description': description.length > 6000 ? description.substring(0, 6000) : description,
        'posted': posted?.toIso8601String(),
        'tags': tags,
        'type': type,
        'salary': salary,
        'logo': logo,
      };

  factory Job.fromJson(Map<String, dynamic> j) => Job(
        id: '${j['id'] ?? ''}',
        title: '${j['title'] ?? ''}',
        company: '${j['company'] ?? ''}',
        location: '${j['location'] ?? ''}',
        url: '${j['url'] ?? ''}',
        source: '${j['source'] ?? ''}',
        sourceUrl: '${j['sourceUrl'] ?? ''}',
        description: '${j['description'] ?? ''}',
        posted: DateTime.tryParse('${j['posted'] ?? ''}'),
        tags: [for (final t in (j['tags'] is List ? j['tags'] as List : const [])) '$t'],
        type: '${j['type'] ?? ''}',
        salary: '${j['salary'] ?? ''}',
        logo: '${j['logo'] ?? ''}',
      );
}

/// Very small HTML to text: enough for job descriptions (lists, paragraphs, entities).
String htmlToText(String html) {
  var s = html
      .replaceAll(RegExp(r'<\s*(script|style)[^>]*>[\s\S]*?<\s*/\s*\1\s*>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<\s*br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<\s*li[^>]*>', caseSensitive: false), '\n• ')
      .replaceAll(RegExp(r'<\s*/\s*(p|div|h[1-6]|ul|ol|tr)\s*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  const entities = {
    '&nbsp;': ' ',
    '&amp;': '&',
    '&lt;': '<',
    '&gt;': '>',
    '&quot;': '"',
    '&#39;': "'",
    '&#039;': "'",
    '&apos;': "'",
    '&rsquo;': "'",
    '&lsquo;': "'",
    '&rdquo;': '"',
    '&ldquo;': '"',
    '&ndash;': '-',
    '&mdash;': '-',
    '&hellip;': '...',
    '&bull;': '•',
  };
  entities.forEach((k, v) => s = s.replaceAll(k, v));
  s = s.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
    final c = int.tryParse(m[1]!);
    return c == null || c > 0x10FFFF ? '' : String.fromCharCode(c);
  });
  s = s.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
    final c = int.tryParse(m[1]!, radix: 16);
    return c == null || c > 0x10FFFF ? '' : String.fromCharCode(c);
  });
  return s
      .split('\n')
      .map((l) => l.replaceAll(RegExp(r'[ \t\r]+'), ' ').trim())
      .join('\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}
