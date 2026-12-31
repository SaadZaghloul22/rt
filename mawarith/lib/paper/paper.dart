// Shared paper documents (copied into each app as lib/paper/paper.dart).
//
// Pages are drawn with Flutter's own text engine, so Arabic and Urdu join and wrap exactly as on screen.
// The same drawing is shown as a preview, shared as a picture, and written into a PDF as page images.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

typedef _Op = void Function(Canvas canvas);

/// One table cell; [flex] is its share of the row.
class PaperCell {
  final String text;
  final double flex;
  final TextAlign align;
  final FontWeight weight;
  final Color? color;
  const PaperCell(this.text, {this.flex = 1, this.align = TextAlign.start, this.weight = FontWeight.w400, this.color});
}

/// A finished document: vector pages of A4 size (595 x 842 points).
class PaperDoc {
  static const width = 595.0;
  static const height = 842.0;

  final String title;
  final List<List<_Op>> _pages;
  final List<double> _used;
  const PaperDoc._(this.title, this._pages, this._used);

  int get pageCount => _pages.length;

  /// How far down the content of [page] goes, with a margin; a short receipt is shared as a short picture.
  double usedHeight(int page) => math.min(height, math.max(300, _used[page] + 28));

  void paint(Canvas canvas, int page) {
    canvas.drawRect(const Rect.fromLTWH(0, 0, width, height), Paint()..color = Colors.white);
    for (final op in _pages[page]) {
      op(canvas);
    }
  }

  Future<ui.Image> image(int page, {double scale = 2.6, bool cropped = false}) async {
    final h = cropped ? usedHeight(page) : height;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(scale)
      ..clipRect(Rect.fromLTWH(0, 0, width, h));
    paint(canvas, page);
    final picture = recorder.endRecording();
    try {
      return await picture.toImage((width * scale).round(), (h * scale).round());
    } finally {
      picture.dispose();
    }
  }

  /// [page] as a PNG without the empty part of the sheet.
  Future<Uint8List> png(int page, {double scale = 2.6}) async {
    final img = await image(page, scale: scale, cropped: true);
    try {
      return (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    } finally {
      img.dispose();
    }
  }

  /// The whole document as a PDF. Pages are drawn and packed one at a time, so a long statement stays light on memory.
  Future<Uint8List> pdf({double scale = 2.4, ValueChanged<int>? onPage}) async {
    final packed = <PdfPageImage>[];
    for (var i = 0; i < pageCount; i++) {
      onPage?.call(i);
      final img = await image(i, scale: scale);
      final data = await img.toByteData();
      final w = img.width, h = img.height;
      img.dispose();
      packed.add(PdfPageImage(w, h, await compute(packRgb, data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes))));
    }
    return writePdf(packed, title);
  }
}

/// RGBA pixels to compressed RGB.
Uint8List packRgb(Uint8List rgba) {
  final rgb = Uint8List(rgba.length ~/ 4 * 3);
  for (var i = 0, o = 0; i < rgba.length; i += 4) {
    rgb[o++] = rgba[i];
    rgb[o++] = rgba[i + 1];
    rgb[o++] = rgba[i + 2];
  }
  return Uint8List.fromList(ZLibEncoder(level: 6).convert(rgb));
}

class PdfPageImage {
  final int width, height;
  final Uint8List data;
  const PdfPageImage(this.width, this.height, this.data);
}

/// A plain PDF 1.4 file with one full-page picture per A4 page.
Uint8List writePdf(List<PdfPageImage> pages, String title) {
  final out = BytesBuilder(copy: false);
  final offsets = <int>[];
  void raw(String s) => out.add(latin1.encode(s));
  void open(int id) {
    assert(id == offsets.length + 1);
    offsets.add(out.length);
    raw('$id 0 obj\n');
  }

  final hexTitle = StringBuffer('FEFF');
  for (final u in title.codeUnits) {
    hexTitle.write(u.toRadixString(16).padLeft(4, '0'));
  }

  raw('%PDF-1.4\n');
  out.add(const [0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);
  open(1);
  raw('<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');
  open(2);
  raw('<< /Type /Pages /Count ${pages.length} /Kids [${[for (var i = 0; i < pages.length; i++) '${4 + i * 3} 0 R'].join(' ')}] >>\nendobj\n');
  open(3);
  raw('<< /Title <$hexTitle> >>\nendobj\n');
  for (final (i, p) in pages.indexed) {
    final id = 4 + i * 3;
    open(id);
    raw('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /XObject << /P ${id + 2} 0 R >> >> /Contents ${id + 1} 0 R >>\nendobj\n');
    const draw = 'q 595 0 0 842 0 0 cm /P Do Q';
    open(id + 1);
    raw('<< /Length ${draw.length} >>\nstream\n$draw\nendstream\nendobj\n');
    open(id + 2);
    raw('<< /Type /XObject /Subtype /Image /Width ${p.width} /Height ${p.height} /ColorSpace /DeviceRGB /BitsPerComponent 8 '
        '/Filter /FlateDecode /Length ${p.data.length} >>\nstream\n');
    out.add(p.data);
    raw('\nendstream\nendobj\n');
  }
  final xref = out.length;
  raw('xref\n0 ${offsets.length + 1}\n0000000000 65535 f \n');
  for (final o in offsets) {
    raw('${o.toString().padLeft(10, '0')} 00000 n \n');
  }
  raw('trailer\n<< /Size ${offsets.length + 1} /Root 1 0 R /Info 3 0 R >>\nstartxref\n$xref\n%%EOF\n');
  return out.takeBytes();
}

/// Lays a document out from top to bottom, starting a new page when one is full.
class PaperBuilder {
  static const margin = 38.0;
  static const _bottom = PaperDoc.height - 46;

  final String title;
  final bool rtl;
  final String fontFamily;
  final Color ink;
  final Color muted;

  /// Small text at the bottom of every page of a document longer than one page.
  final String Function(int page, int pages)? pageLabel;

  PaperBuilder({required this.title, required this.rtl, this.fontFamily = 'Cairo', this.ink = const Color(0xFF1A2230), this.muted = const Color(0xFF6B7385), this.pageLabel});

  final _pages = <List<_Op>>[[]];
  final _used = <double>[0];
  double y = margin;

  double get _innerWidth => PaperDoc.width - margin * 2;
  TextDirection get _dir => rtl ? TextDirection.rtl : TextDirection.ltr;

  void _draw(_Op op) => _pages.last.add(op);
  void _advance(double h) {
    y += h;
    _used.last = math.max(_used.last, y);
  }

  void newPage() {
    _pages.add([]);
    _used.add(0);
    y = margin;
  }

  /// Starts a new page unless [h] more points fit on this one.
  bool need(double h) {
    if (y + h <= _bottom) return false;
    newPage();
    return true;
  }

  void gap(double h) => _advance(h);

  TextPainter _painter(String s, double size, FontWeight weight, Color color, TextAlign align, double width, {int? maxLines}) => TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontFamily: fontFamily, fontSize: size, fontWeight: weight, color: color, height: 1.45)),
        textDirection: _dir,
        textAlign: align,
        maxLines: maxLines,
        ellipsis: maxLines == null ? null : '…',
      )..layout(minWidth: width, maxWidth: width);

  /// A paragraph across the page.
  void text(String s, {double size = 11, FontWeight weight = FontWeight.w400, Color? color, TextAlign align = TextAlign.start, double after = 4}) {
    final p = _painter(s, size, weight, color ?? ink, align, _innerWidth);
    need(p.height);
    final at = Offset(margin, y);
    _draw((c) => p.paint(c, at));
    _advance(p.height + after);
  }

  /// The coloured strip at the top: a big name, a smaller line under it.
  void banner(String big, {String small = '', required Color color}) {
    final a = _painter(big, 24, FontWeight.w800, Colors.white, TextAlign.start, _innerWidth, maxLines: 2);
    final b = small.isEmpty ? null : _painter(small, 12.5, FontWeight.w400, Colors.white.withValues(alpha: .86), TextAlign.start, _innerWidth, maxLines: 2);
    const pad = 20.0;
    final h = pad * 2 + a.height + (b?.height ?? 0);
    _draw((c) {
      c.drawRect(Rect.fromLTWH(0, 0, PaperDoc.width, h), Paint()..color = color);
      a.paint(c, const Offset(margin, pad));
      b?.paint(c, Offset(margin, pad + a.height));
    });
    y = h;
    _advance(18);
  }

  /// Two blocks side by side; the first one is on the reading side.
  void pair(List<(String, double, FontWeight, Color?)> first, List<(String, double, FontWeight, Color?)> second) {
    final w = _innerWidth / 2 - 8;
    final secondAlign = rtl ? TextAlign.left : TextAlign.right;
    final a = [for (final (s, size, weight, color) in first) _painter(s, size, weight, color ?? ink, TextAlign.start, w)];
    final b = [for (final (s, size, weight, color) in second) _painter(s, size, weight, color ?? ink, secondAlign, w)];
    double sum(List<TextPainter> l) => l.fold(0, (t, p) => t + p.height + 2);
    final h = math.max(sum(a), sum(b));
    need(h);
    final startX = rtl ? PaperDoc.width - margin - w : margin;
    final endX = rtl ? margin : PaperDoc.width - margin - w;
    void column(List<TextPainter> list, double x) {
      var at = y;
      for (final p in list) {
        final o = Offset(x, at);
        _draw((c) => p.paint(c, o));
        at += p.height + 2;
      }
    }

    column(a, startX);
    column(b, endX);
    _advance(h + 8);
  }

  /// A table that repeats its header when it runs onto a new page.
  void table({required List<PaperCell> header, required List<List<PaperCell>> rows, required Color color, double size = 10.5}) {
    _row(header, size: size, fill: color, onFill: true);
    for (final (i, r) in rows.indexed) {
      if (y + _rowHeight(r, size) > _bottom) {
        newPage();
        _row(header, size: size, fill: color, onFill: true);
      }
      _row(r, size: size, fill: i.isOdd ? const Color(0xFFF5F6F9) : null);
    }
    gap(8);
  }

  /// Name and value lines boxed at the end of a table; the last can be [strong].
  void totals(List<(String, String, bool)> lines, {required Color color}) {
    for (final (name, value, strong) in lines) {
      _row(
        [
          PaperCell(name, flex: 3, weight: strong ? FontWeight.w800 : FontWeight.w600, color: strong ? Colors.white : null),
          PaperCell(value, flex: 2, align: TextAlign.end, weight: FontWeight.w800, color: strong ? Colors.white : null),
        ],
        size: strong ? 15 : 13,
        fill: strong ? color : null,
        line: !strong,
      );
    }
    gap(10);
  }

  static const _padX = 8.0;
  static const _padY = 5.0;

  List<(TextPainter, double, double)> _layout(List<PaperCell> cells, double size, {bool onFill = false}) {
    final total = cells.fold<double>(0, (t, c) => t + c.flex);
    var used = 0.0;
    return [
      for (final c in cells)
        () {
          final w = _innerWidth * c.flex / total;
          final x = rtl ? PaperDoc.width - margin - used - w : margin + used;
          used += w;
          final p = _painter(c.text, size, onFill ? FontWeight.w700 : c.weight, onFill ? Colors.white : (c.color ?? ink), c.align, math.max(8, w - _padX * 2));
          return (p, x + _padX, w);
        }(),
    ];
  }

  double _rowHeight(List<PaperCell> cells, double size) => _layout(cells, size).fold<double>(0, (h, c) => math.max(h, c.$1.height)) + _padY * 2;

  void _row(List<PaperCell> cells, {required double size, Color? fill, bool onFill = false, bool line = true}) {
    final laid = _layout(cells, size, onFill: onFill);
    final h = laid.fold<double>(0, (t, c) => math.max(t, c.$1.height)) + _padY * 2;
    need(h);
    final top = y;
    _draw((c) {
      final box = Rect.fromLTWH(margin, top, _innerWidth, h);
      if (fill != null) c.drawRect(box, Paint()..color = fill);
      if (line && fill == null) {
        c.drawLine(box.bottomLeft, box.bottomRight, Paint()
          ..color = const Color(0xFFDDE1E8)
          ..strokeWidth = .7);
      }
      for (final (p, x, _) in laid) {
        p.paint(c, Offset(x, top + _padY));
      }
    });
    _advance(h);
  }

  PaperDoc build() {
    final label = pageLabel;
    if (label != null && _pages.length > 1) {
      for (final (i, page) in _pages.indexed) {
        final p = _painter(label(i + 1, _pages.length), 9, FontWeight.w400, muted, TextAlign.center, _innerWidth);
        page.add((c) => p.paint(c, const Offset(margin, PaperDoc.height - 32)));
        _used[i] = PaperDoc.height;
      }
    }
    return PaperDoc._(title, _pages, _used);
  }
}

/// Keeps a phone number or a code in its own direction inside Arabic text.
String ltr(String s) => '\u2066$s\u2069';

/// The pages of a document, scaled to the width of the screen.
class PaperPreview extends StatelessWidget {
  final PaperDoc doc;
  final EdgeInsets padding;
  const PaperPreview(this.doc, {super.key, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) => ListView.separated(
        padding: padding,
        itemCount: doc.pageCount,
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        itemBuilder: (_, i) {
          final h = doc.pageCount == 1 ? doc.usedHeight(i) : PaperDoc.height;
          return AspectRatio(
            aspectRatio: PaperDoc.width / h,
            child: DecoratedBox(
              decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 3))]),
              child: ClipRect(child: CustomPaint(painter: _PagePainter(doc, i))),
            ),
          );
        },
      );
}

class _PagePainter extends CustomPainter {
  final PaperDoc doc;
  final int page;
  const _PagePainter(this.doc, this.page);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / PaperDoc.width);
    doc.paint(canvas, page);
  }

  @override
  bool shouldRepaint(_PagePainter old) => old.doc != doc || old.page != page;
}
