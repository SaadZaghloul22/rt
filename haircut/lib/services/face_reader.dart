import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Where the measuring lines start, as fractions of the photo's width and height.
@immutable
class FaceLines {
  final double top;
  final double chin;
  final double foreheadL, foreheadR;
  final double cheekL, cheekR;
  final double jawL, jawR;
  const FaceLines({
    required this.top,
    required this.chin,
    required this.foreheadL,
    required this.foreheadR,
    required this.cheekL,
    required this.cheekR,
    required this.jawL,
    required this.jawR,
  });

  /// Used when no face was found: the user places the lines by hand.
  static const middle = FaceLines(top: .22, chin: .74, foreheadL: .33, foreheadR: .67, cheekL: .29, cheekR: .71, jawL: .34, jawR: .66);

  double get height => chin - top;
  double get foreheadY => top + height * .24;
  double get cheekY => top + height * .5;
  double get jawY => top + height * .78;

  FaceLines copyWith({
    double? top,
    double? chin,
    double? foreheadL,
    double? foreheadR,
    double? cheekL,
    double? cheekR,
    double? jawL,
    double? jawR,
  }) =>
      FaceLines(
        top: top ?? this.top,
        chin: chin ?? this.chin,
        foreheadL: foreheadL ?? this.foreheadL,
        foreheadR: foreheadR ?? this.foreheadR,
        cheekL: cheekL ?? this.cheekL,
        cheekR: cheekR ?? this.cheekR,
        jawL: jawL ?? this.jawL,
        jawR: jawR ?? this.jawR,
      );

  /// Reads the lines off the outline of a face. [outline] is in photo fractions.
  /// The detector's outline starts below the hairline, so the top is moved up a little.
  static FaceLines? fromOutline(List<ui.Offset> outline) {
    if (outline.length < 8) return null;
    final top = outline.map((p) => p.dy).reduce(min);
    final chin = outline.map((p) => p.dy).reduce(max);
    final h = chin - top;
    if (h < .05) return null;
    (double, double) across(double y) {
      final xs = <double>[];
      for (var i = 0; i < outline.length; i++) {
        final a = outline[i], b = outline[(i + 1) % outline.length];
        if ((a.dy - y) * (b.dy - y) > 0 || a.dy == b.dy) continue;
        xs.add(a.dx + (b.dx - a.dx) * (y - a.dy) / (b.dy - a.dy));
      }
      if (xs.length < 2) {
        final all = outline.map((p) => p.dx);
        return (all.reduce(min), all.reduce(max));
      }
      return (xs.reduce(min), xs.reduce(max));
    }

    final l = FaceLines(top: max(0, top - h * .10), chin: min(1, chin), foreheadL: 0, foreheadR: 0, cheekL: 0, cheekR: 0, jawL: 0, jawR: 0);
    final f = across(max(top + h * .02, l.foreheadY)), c = across(l.cheekY), j = across(l.jawY);
    return l.copyWith(foreheadL: f.$1, foreheadR: f.$2, cheekL: c.$1, cheekR: c.$2, jawL: j.$1, jawR: j.$2);
  }
}

class FaceFound {
  final FaceLines lines;

  /// False when the lines are only a starting guess.
  final bool detected;

  /// The head was turned or tilted, so the widths may be off.
  final bool turned;
  const FaceFound(this.lines, {required this.detected, this.turned = false});
}

abstract class FaceReader {
  Future<FaceFound> read(String path, ui.Size photo);
}

/// Google's on-device face detector. The model ships inside the app; no photo leaves the phone.
class MlFaceReader implements FaceReader {
  @override
  Future<FaceFound> read(String path, ui.Size photo) async {
    final detector = FaceDetector(options: FaceDetectorOptions(enableContours: true, performanceMode: FaceDetectorMode.accurate, minFaceSize: .2));
    try {
      final faces = await detector.processImage(InputImage.fromFile(File(path)));
      if (faces.isEmpty) return const FaceFound(FaceLines.middle, detected: false);
      faces.sort((a, b) => (b.boundingBox.width * b.boundingBox.height).compareTo(a.boundingBox.width * a.boundingBox.height));
      final face = faces.first;
      final points = face.contours[FaceContourType.face]?.points ?? const [];
      final lines = FaceLines.fromOutline([for (final p in points) ui.Offset(p.x / photo.width, p.y / photo.height)]);
      if (lines == null) return const FaceFound(FaceLines.middle, detected: false);
      final turned = (face.headEulerAngleY ?? 0).abs() > 12 || (face.headEulerAngleZ ?? 0).abs() > 10;
      return FaceFound(lines, detected: true, turned: turned);
    } catch (e) {
      debugPrint('face: $e');
      return const FaceFound(FaceLines.middle, detected: false);
    } finally {
      await detector.close();
    }
  }
}
