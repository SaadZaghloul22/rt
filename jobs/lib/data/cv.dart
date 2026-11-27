/// The CV the user builds. Plain data, stored as JSON on the device only.
class Experience {
  String role;
  String company;
  String start;
  String end;
  List<String> bullets;

  Experience({this.role = '', this.company = '', this.start = '', this.end = '', List<String>? bullets})
      : bullets = bullets ?? [];

  bool get isEmpty => role.trim().isEmpty && company.trim().isEmpty && bullets.every((b) => b.trim().isEmpty);

  Map<String, dynamic> toJson() => {'role': role, 'company': company, 'start': start, 'end': end, 'bullets': bullets};

  factory Experience.fromJson(Map<String, dynamic> j) => Experience(
        role: _s(j['role']),
        company: _s(j['company']),
        start: _s(j['start']),
        end: _s(j['end']),
        bullets: _list(j['bullets']),
      );

  Experience copy() => Experience(role: role, company: company, start: start, end: end, bullets: [...bullets]);
}

class Education {
  String degree;
  String school;
  String year;

  Education({this.degree = '', this.school = '', this.year = ''});

  bool get isEmpty => degree.trim().isEmpty && school.trim().isEmpty;

  Map<String, dynamic> toJson() => {'degree': degree, 'school': school, 'year': year};

  factory Education.fromJson(Map<String, dynamic> j) =>
      Education(degree: _s(j['degree']), school: _s(j['school']), year: _s(j['year']));

  Education copy() => Education(degree: degree, school: school, year: year);
}

class Cv {
  /// Language the CV content is written in: 'ar' or 'en'. Decides PDF direction.
  String lang;
  String name;
  String title;
  String email;
  String phone;
  String location;
  String summary;
  List<Experience> experience;
  List<Education> education;
  List<String> skills;
  List<String> languages;
  int template;

  Cv({
    this.lang = 'ar',
    this.name = '',
    this.title = '',
    this.email = '',
    this.phone = '',
    this.location = '',
    this.summary = '',
    List<Experience>? experience,
    List<Education>? education,
    List<String>? skills,
    List<String>? languages,
    this.template = 0,
  })  : experience = experience ?? [],
        education = education ?? [],
        skills = skills ?? [],
        languages = languages ?? [];

  bool get isEmpty =>
      name.trim().isEmpty &&
      title.trim().isEmpty &&
      summary.trim().isEmpty &&
      experience.every((e) => e.isEmpty) &&
      education.every((e) => e.isEmpty) &&
      skills.isEmpty;

  /// 0..100 — how complete the CV is; drives the progress hint in the editor.
  int get completeness {
    var score = 0;
    if (name.trim().isNotEmpty) score += 10;
    if (title.trim().isNotEmpty) score += 10;
    if (email.trim().isNotEmpty || phone.trim().isNotEmpty) score += 10;
    if (location.trim().isNotEmpty) score += 5;
    if (summary.trim().length >= 60) score += 20;
    if (experience.any((e) => !e.isEmpty)) score += 20;
    if (education.any((e) => !e.isEmpty)) score += 10;
    if (skills.length >= 4) score += 10;
    if (languages.isNotEmpty) score += 5;
    return score;
  }

  Map<String, dynamic> toJson() => {
        'lang': lang,
        'name': name,
        'title': title,
        'email': email,
        'phone': phone,
        'location': location,
        'summary': summary,
        'experience': experience.map((e) => e.toJson()).toList(),
        'education': education.map((e) => e.toJson()).toList(),
        'skills': skills,
        'languages': languages,
        'template': template,
      };

  factory Cv.fromJson(Map<String, dynamic> j) => Cv(
        lang: j['lang'] == 'en' ? 'en' : 'ar',
        name: _s(j['name']),
        title: _s(j['title']),
        email: _s(j['email']),
        phone: _s(j['phone']),
        location: _s(j['location']),
        summary: _s(j['summary']),
        experience: [
          for (final e in (j['experience'] is List ? j['experience'] as List : const []))
            if (e is Map) Experience.fromJson(Map<String, dynamic>.from(e)),
        ],
        education: [
          for (final e in (j['education'] is List ? j['education'] as List : const []))
            if (e is Map) Education.fromJson(Map<String, dynamic>.from(e)),
        ],
        skills: _list(j['skills']),
        languages: _list(j['languages']),
        template: j['template'] is int ? j['template'] as int : 0,
      );

  Cv copy() => Cv.fromJson(toJson());

  /// Compact plain-text form handed to the AI as context.
  String toPlainText() {
    final b = StringBuffer();
    if (name.isNotEmpty) b.writeln('Name: $name');
    if (title.isNotEmpty) b.writeln('Title: $title');
    if (location.isNotEmpty) b.writeln('Location: $location');
    if (summary.isNotEmpty) b.writeln('Summary: $summary');
    for (final e in experience.where((e) => !e.isEmpty)) {
      b.writeln('Experience: ${e.role} at ${e.company} (${e.start} - ${e.end})');
      for (final x in e.bullets.where((x) => x.trim().isNotEmpty)) {
        b.writeln('  - $x');
      }
    }
    for (final e in education.where((e) => !e.isEmpty)) {
      b.writeln('Education: ${e.degree}, ${e.school} ${e.year}');
    }
    if (skills.isNotEmpty) b.writeln('Skills: ${skills.join(', ')}');
    if (languages.isNotEmpty) b.writeln('Languages: ${languages.join(', ')}');
    return b.toString().trim();
  }
}

String _s(Object? v) => v == null ? '' : v.toString().trim();

List<String> _list(Object? v) {
  if (v is List) return [for (final x in v) if (x != null && x.toString().trim().isNotEmpty) x.toString().trim()];
  if (v is String && v.trim().isNotEmpty) {
    return v.split(RegExp(r'[,\n،]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }
  return [];
}
