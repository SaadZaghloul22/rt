import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/cv.dart';
import 'pdf_cv.dart';
import 'store_prompts.dart';

/// Builds the cover letter PDF and opens the share sheet.
Future<void> shareLetterPdf(Cv cv, String letter) async {
  final bytes = await buildLetterPdf(
    cv,
    letter,
    regular: await rootBundle.load('assets/fonts/Cairo_400Regular.ttf'),
    bold: await rootBundle.load('assets/fonts/Cairo_700Bold.ttf'),
  );
  final dir = await getTemporaryDirectory();
  final who = cv.name.trim().isEmpty ? '' : '-${cv.name.trim().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-')}';
  final file = File('${dir.path}/Cover-letter$who.pdf');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'application/pdf')]));
  await StorePrompts.maybeAskReview();
}
