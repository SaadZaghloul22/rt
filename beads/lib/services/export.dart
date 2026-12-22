import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/beads.dart';
import '../data/pattern.dart';
import '../widgets/grid.dart';

/// The finished picture on white, large enough to print or post.
Future<Uint8List> beadPng(Pattern p, Brand brand) async {
  final cell = (2200 / max(p.w, p.h)).clamp(12, 56).toDouble();
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final w = p.w * cell + 2 * cell, h = p.h * cell + 2 * cell;
  canvas.drawRect(ui.Rect.fromLTWH(0, 0, w, h), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  canvas.translate(cell, cell);
  paintBeads(canvas, p, brand, cell, pegs: false);
  final image = await recorder.endRecording().toImage(w.ceil(), h.ceil());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

const _signs = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghkmnpqrstuvwxyz23456789+*#%&@=?';

/// First a page with the picture and the shopping list, then every board at its real size.
Future<Uint8List> beadPdf(Pattern p, Brand brand, Map<String, String> words, {required String title}) async {
  final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo_600SemiBold.ttf'));
  final doc = pw.Document(title: title, theme: pw.ThemeData.withFont(base: font, bold: font));
  final counts = p.counts;
  final sign = {for (var i = 0; i < counts.length; i++) counts[i].key: _signs[i % _signs.length]};
  PdfColor tint(int c) => PdfColor.fromInt(0xFF000000 | brand.beads[c].rgb);
  PdfColor over(int c) => brand.beads[c].lab[0] > 62 ? PdfColors.black : PdfColors.white;

  final side = min(PdfPageFormat.a4.width - 80, 300.0);
  final cell = side / max(p.w, p.h);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(40),
    build: (_) => [
      pw.Center(
        child: pw.CustomPaint(
          size: PdfPoint(p.w * cell, p.h * cell),
          painter: (g, size) => _dots(g, p, 0, 0, p.w, p.h, cell, size.y, tint, null, null, null),
        ),
      ),
      pw.SizedBox(height: 18),
      pw.Text('${words['pdfList']}  (${brand.name}, ${p.total})', style: const pw.TextStyle(fontSize: 15)),
      pw.SizedBox(height: 8),
      pw.Wrap(spacing: 14, runSpacing: 6, children: [
        for (final e in counts)
          pw.SizedBox(
            width: 158,
            child: pw.Row(children: [
              pw.Container(
                width: 17,
                height: 17,
                alignment: pw.Alignment.center,
                decoration: pw.BoxDecoration(color: tint(e.key), shape: pw.BoxShape.circle, border: pw.Border.all(width: .5, color: PdfColors.grey600)),
                child: pw.Text(sign[e.key]!, style: pw.TextStyle(fontSize: 9, color: over(e.key))),
              ),
              pw.SizedBox(width: 6),
              pw.Expanded(child: pw.Text('${brand.beads[e.key].code}  ${brand.beads[e.key].name}', maxLines: 1, style: const pw.TextStyle(fontSize: 9))),
              pw.Text('${e.value}', style: const pw.TextStyle(fontSize: 11)),
            ]),
          ),
      ]),
    ],
  ));

  final pitch = brand.pitch * PdfPageFormat.mm;
  final across = (p.w / peg).ceil(), down = (p.h / peg).ceil();
  for (var by = 0; by < down; by++) {
    for (var bx = 0; bx < across; bx++) {
      final w = min(peg, p.w - bx * peg), h = min(peg, p.h - by * peg);
      if ([for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) p.at(bx * peg + x, by * peg + y)].every((c) => c < 0)) continue;
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('${words['pdfBoard']} ${by * across + bx + 1} / ${across * down}', style: const pw.TextStyle(fontSize: 16)),
          pw.SizedBox(height: 14),
          pw.Center(
            child: pw.CustomPaint(
              size: PdfPoint(w * pitch, h * pitch),
              painter: (g, size) => _dots(g, p, bx * peg, by * peg, w, h, pitch, size.y, tint, sign, over, font.getFont(context)),
            ),
          ),
          pw.SizedBox(height: 22),
          pw.Container(width: 5 * PdfPageFormat.cm, height: 2, color: PdfColors.black),
          pw.SizedBox(height: 4),
          pw.Text(words['pdfScale']!, style: const pw.TextStyle(fontSize: 10)),
        ]),
      ));
    }
  }
  return doc.save();
}

/// Beads as circles, with their signs when [sign] is given. PDF counts y from the bottom.
void _dots(PdfGraphics g, Pattern p, int x0, int y0, int w, int h, double cell, double top, PdfColor Function(int) tint, Map<int, String>? sign, PdfColor Function(int)? over, PdfFont? font) {
  g
    ..setStrokeColor(PdfColors.grey400)
    ..setLineWidth(.3);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final c = p.at(x0 + x, y0 + y);
      final cx = (x + .5) * cell, cy = top - (y + .5) * cell;
      if (c < 0) {
        if (sign != null) {
          g
            ..setFillColor(PdfColors.grey400)
            ..drawEllipse(cx, cy, cell * .1, cell * .1)
            ..fillPath();
        }
        continue;
      }
      g
        ..setFillColor(tint(c))
        ..drawEllipse(cx, cy, cell * .47, cell * .47)
        ..fillPath();
      if (sign != null && font != null) {
        g
          ..drawEllipse(cx, cy, cell * .47, cell * .47)
          ..strokePath();
        final s = cell * .56;
        final m = font.stringMetrics(sign[c]!) * s;
        g
          ..setFillColor(over!(c))
          ..drawString(font, s, sign[c]!, cx - m.width / 2, cy - s * .27);
      }
    }
  }
}
