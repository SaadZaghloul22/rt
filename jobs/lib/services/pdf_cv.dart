import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/cv.dart';

const templateCount = 2;

const _labels = {
  'ar': {
    'summary': 'نبذة مهنية',
    'experience': 'الخبرات العملية',
    'education': 'التعليم',
    'skills': 'المهارات',
    'languages': 'اللغات',
    'contact': 'التواصل',
    'present': 'حتى الآن',
  },
  'en': {
    'summary': 'Profile',
    'experience': 'Experience',
    'education': 'Education',
    'skills': 'Skills',
    'languages': 'Languages',
    'contact': 'Contact',
    'present': 'Present',
  },
};

/// Renders the CV as an A4 PDF. Fonts are passed in so the same code runs in the
/// app (asset bundle) and in tests (files). Cairo covers Arabic and Latin.
Future<Uint8List> buildCvPdf(Cv cv, {required ByteData regular, required ByteData bold}) async {
  final base = pw.Font.ttf(regular);
  final strong = pw.Font.ttf(bold);
  final rtl = cv.lang == 'ar';
  final l = _labels[cv.lang]!;
  final doc = pw.Document(title: cv.name.isEmpty ? 'CV' : cv.name, author: cv.name, creator: 'Job Search AI');
  final theme = pw.ThemeData.withFont(base: base, bold: strong);
  final dir = rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr;

  final exp = cv.experience.where((e) => !e.isEmpty).toList();
  final edu = cv.education.where((e) => !e.isEmpty).toList();

  if (cv.template == 1) {
    _modern(doc, cv, l, theme, dir, exp, edu);
  } else {
    _classic(doc, cv, l, theme, dir, exp, edu);
  }
  return doc.save();
}

const _ink = PdfColor.fromInt(0xFF1B1A2B);
const _muted = PdfColor.fromInt(0xFF5C5A72);
const _accent = PdfColor.fromInt(0xFF2E2391);
const _side = PdfColor.fromInt(0xFF241C78);

String _period(Experience e, Map<String, String> l) {
  final s = e.start.trim();
  final en = e.end.trim().isEmpty && s.isNotEmpty ? l['present']! : e.end.trim();
  if (s.isEmpty && en.isEmpty) return '';
  if (s.isEmpty) return en;
  return '$s – $en';
}

List<String> _contacts(Cv cv) => [cv.email, cv.phone, cv.location].map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

pw.Widget _bullet(String text, {PdfColor color = _ink}) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Container(
          width: 3.5,
          height: 3.5,
          margin: const pw.EdgeInsets.only(top: 6, left: 5, right: 5),
          decoration: const pw.BoxDecoration(color: _accent, shape: pw.BoxShape.circle),
        ),
        pw.Expanded(child: pw.Text(text, style: pw.TextStyle(fontSize: 10, color: color, lineSpacing: 2))),
      ]),
    );

pw.Widget _expBlock(Experience e, Map<String, String> l) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
            child: pw.Text(e.role, style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold, color: _ink)),
          ),
          if (_period(e, l).isNotEmpty) pw.Text(_period(e, l), style: const pw.TextStyle(fontSize: 9, color: _muted)),
        ]),
        if (e.company.trim().isNotEmpty)
          pw.Text(e.company, style: const pw.TextStyle(fontSize: 10, color: _accent)),
        pw.SizedBox(height: 3),
        for (final b in e.bullets.where((b) => b.trim().isNotEmpty)) _bullet(b),
      ]),
    );

pw.Widget _eduBlock(Education e, {PdfColor ink = _ink, PdfColor muted = _muted}) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(e.degree, style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: ink)),
        pw.Text([e.school, e.year].where((x) => x.trim().isNotEmpty).join(' · '), style: pw.TextStyle(fontSize: 9.5, color: muted)),
      ]),
    );

void _classic(pw.Document doc, Cv cv, Map<String, String> l, pw.ThemeData theme, pw.TextDirection dir, List<Experience> exp,
    List<Education> edu) {
  pw.Widget heading(String t) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 12, bottom: 6),
        padding: const pw.EdgeInsets.only(bottom: 3),
        decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _accent, width: 1.2))),
        child: pw.Text(t, style: pw.TextStyle(fontSize: 12.5, fontWeight: pw.FontWeight.bold, color: _accent)),
      );
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    theme: theme,
    textDirection: dir,
    margin: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 36),
    build: (_) => [
      pw.Text(cv.name.isEmpty ? '—' : cv.name, style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: _ink)),
      if (cv.title.trim().isNotEmpty) pw.Text(cv.title, style: const pw.TextStyle(fontSize: 13, color: _accent)),
      if (_contacts(cv).isNotEmpty) ...[
        pw.SizedBox(height: 4),
        pw.Text(_contacts(cv).join('   |   '), style: const pw.TextStyle(fontSize: 9.5, color: _muted)),
      ],
      if (cv.summary.trim().isNotEmpty) ...[
        heading(l['summary']!),
        pw.Text(cv.summary, style: const pw.TextStyle(fontSize: 10.5, color: _ink, lineSpacing: 2.5)),
      ],
      if (exp.isNotEmpty) ...[heading(l['experience']!), for (final e in exp) _expBlock(e, l)],
      if (edu.isNotEmpty) ...[heading(l['education']!), for (final e in edu) _eduBlock(e)],
      if (cv.skills.isNotEmpty) ...[
        heading(l['skills']!),
        pw.Wrap(spacing: 6, runSpacing: 6, children: [
          for (final s in cv.skills)
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: pw.BoxDecoration(color: const PdfColor.fromInt(0xFFEEECFA), borderRadius: pw.BorderRadius.circular(8)),
              child: pw.Text(s, style: const pw.TextStyle(fontSize: 9.5, color: _ink)),
            ),
        ]),
      ],
      if (cv.languages.isNotEmpty) ...[
        heading(l['languages']!),
        pw.Text(cv.languages.join('  ·  '), style: const pw.TextStyle(fontSize: 10.5, color: _ink)),
      ],
    ],
  ));
}

void _modern(pw.Document doc, Cv cv, Map<String, String> l, pw.ThemeData theme, pw.TextDirection dir, List<Experience> exp,
    List<Education> edu) {
  const white = PdfColors.white;
  const soft = PdfColor.fromInt(0xFFD5D1FF);
  const coral = PdfColor.fromInt(0xFFFF7A45);
  const band = 122.0;
  pw.Widget head(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
        child: pw.Row(children: [
          pw.Container(width: 14, height: 3, color: coral),
          pw.SizedBox(width: 6),
          pw.Text(t, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _accent)),
        ]),
      );
  doc.addPage(pw.MultiPage(
    pageTheme: pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      theme: theme,
      textDirection: dir,
      margin: const pw.EdgeInsets.fromLTRB(40, 0, 40, 34),
      // Full-width colour band behind the header on the first page only.
      buildBackground: (ctx) => ctx.pageNumber == 1
          ? pw.FullPage(
              ignoreMargins: true,
              child: pw.Column(children: [
                pw.Container(height: band, color: _side),
                pw.Container(height: 4, color: coral),
                pw.Expanded(child: pw.Container()),
              ]),
            )
          : pw.Container(),
    ),
    header: (ctx) => ctx.pageNumber == 1 ? pw.Container() : pw.SizedBox(height: 30),
    build: (ctx) => [
      pw.Container(
        height: band,
        alignment: dir == pw.TextDirection.rtl ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
        child: pw.Column(mainAxisSize: pw.MainAxisSize.min, crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(cv.name.isEmpty ? '—' : cv.name, style: pw.TextStyle(fontSize: 23, fontWeight: pw.FontWeight.bold, color: white)),
          if (cv.title.trim().isNotEmpty) pw.Text(cv.title, style: const pw.TextStyle(fontSize: 12.5, color: soft)),
          if (_contacts(cv).isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 5),
              child: pw.Text(_contacts(cv).join('   ·   '), style: const pw.TextStyle(fontSize: 9.5, color: white)),
            ),
        ]),
      ),
      pw.SizedBox(height: 10),
      if (cv.summary.trim().isNotEmpty) ...[
        head(l['summary']!),
        pw.Text(cv.summary, style: const pw.TextStyle(fontSize: 10.5, color: _ink, lineSpacing: 2.5)),
      ],
      if (exp.isNotEmpty) ...[head(l['experience']!), for (final e in exp) _expBlock(e, l)],
      if (edu.isNotEmpty) ...[head(l['education']!), for (final e in edu) _eduBlock(e)],
      if (cv.skills.isNotEmpty) ...[
        head(l['skills']!),
        pw.Wrap(spacing: 6, runSpacing: 6, children: [
          for (final s in cv.skills)
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: pw.BoxDecoration(border: pw.Border.all(color: _accent, width: .8), borderRadius: pw.BorderRadius.circular(8)),
              child: pw.Text(s, style: const pw.TextStyle(fontSize: 9.5, color: _accent)),
            ),
        ]),
      ],
      if (cv.languages.isNotEmpty) ...[
        head(l['languages']!),
        pw.Text(cv.languages.join('  ·  '), style: const pw.TextStyle(fontSize: 10.5, color: _ink)),
      ],
    ],
  ));
}


/// A cover letter as an A4 PDF: the sender's name and contacts on top, the date,
/// then the letter. Direction follows the letter's script.
Future<Uint8List> buildLetterPdf(Cv cv, String letter, {required ByteData regular, required ByteData bold, DateTime? date}) async {
  final base = pw.Font.ttf(regular);
  final strong = pw.Font.ttf(bold);
  final rtl = RegExp(r'[؀-ۿ]').hasMatch(letter);
  final dir = rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  final d = date ?? DateTime.now();
  final dateText = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  final doc = pw.Document(title: cv.name.isEmpty ? 'Cover letter' : cv.name, author: cv.name, creator: 'Job Search AI');
  final paragraphs = letter.split(RegExp(r'\n\s*\n')).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    theme: pw.ThemeData.withFont(base: base, bold: strong),
    textDirection: dir,
    margin: const pw.EdgeInsets.symmetric(horizontal: 48, vertical: 44),
    build: (_) => [
      if (cv.name.trim().isNotEmpty)
        pw.Text(cv.name, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _ink)),
      if (cv.title.trim().isNotEmpty) pw.Text(cv.title, style: const pw.TextStyle(fontSize: 12, color: _accent)),
      if (_contacts(cv).isNotEmpty)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 4),
          child: pw.Text(_contacts(cv).join('   |   '), style: const pw.TextStyle(fontSize: 9.5, color: _muted)),
        ),
      pw.Container(
        margin: const pw.EdgeInsets.symmetric(vertical: 14),
        height: 1.2,
        color: _accent,
      ),
      pw.Text(dateText, style: const pw.TextStyle(fontSize: 10, color: _muted)),
      pw.SizedBox(height: 14),
      for (final p in paragraphs)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 10),
          child: pw.Text(p, style: const pw.TextStyle(fontSize: 11.5, color: _ink, lineSpacing: 3)),
        ),
    ],
  ));
  return doc.save();
}
