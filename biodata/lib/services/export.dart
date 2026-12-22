import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../art/paper.dart';

class _Raw {
  final Uint8List rgba;
  final int width, height;
  const _Raw(this.rgba, this.width, this.height);
}

Uint8List _jpg(_Raw r) => img.encodeJpg(
      img.Image.fromBytes(width: r.width, height: r.height, bytes: r.rgba.buffer, bytesOffset: r.rgba.offsetInBytes, numChannels: 4).convert(numChannels: 3),
      quality: 93,
    );

/// The page as a sharp JPEG (A4 at about 260 dots per inch); null when the page is not on screen.
Future<Uint8List?> pagePicture(GlobalKey key) async {
  final image = await grab(key, 3.6);
  if (image == null) return null;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final raw = _Raw(data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), image.width, image.height);
  image.dispose();
  return compute(_jpg, raw);
}

/// A one-page A4 file. The page is a picture, so Urdu, Bengali and Hindi look right in every reader.
Future<Uint8List> pagePdf(Uint8List jpg, String title) {
  final doc = pw.Document(title: title);
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: pw.EdgeInsets.zero,
    build: (_) => pw.Image(pw.MemoryImage(jpg), fit: pw.BoxFit.fill, width: PdfPageFormat.a4.width, height: PdfPageFormat.a4.height),
  ));
  return doc.save();
}

/// A file name every phone accepts.
String fileName(String name) {
  final clean = name.replaceAll(RegExp(r'[\\/:*?"<>|\n\r\t]'), ' ').trim().replaceAll(RegExp(r'\s+'), '-');
  return clean.isEmpty ? 'Biodata' : '$clean-Biodata';
}
