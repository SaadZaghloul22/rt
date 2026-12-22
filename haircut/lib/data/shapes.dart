import 'dart:math';

enum FaceShape {
  oval('بيضاوي', 'الوش أطول من عرضه بشوية، والدقن ناعم، والجبهة أعرض حاجة بسيطة من الفك.'),
  round('دائري', 'الطول والعرض قريبين من بعض، والخدود أعرض منطقة، والفك ناعم من غير زوايا.'),
  square('مربع', 'الجبهة والخدود والفك تقريبًا بنفس العرض، وزاوية الفك واضحة.'),
  oblong('طويل', 'الوش أطول بوضوح من عرضه، والجوانب شبه مستقيمة.'),
  heart('قلب', 'الجبهة أعرض من الفك، والوش بيضيق لحد دقن مدبب.'),
  diamond('ماسي', 'الخدود أعرض منطقة، والجبهة والفك أضيق منها.'),
  triangle('مثلث', 'الفك أعرض من الجبهة، والوش بيوسع لتحت.');

  final String label;
  final String look;
  const FaceShape(this.label, this.look);

  /// Half widths at the forehead, cheekbones and jaw, and the half length, for drawing.
  ({double brow, double cheek, double jaw, double chin, double length}) get frame => switch (this) {
        FaceShape.oval => (brow: .62, cheek: .70, jaw: .53, chin: .20, length: 1.0),
        FaceShape.round => (brow: .65, cheek: .78, jaw: .64, chin: .32, length: .90),
        FaceShape.square => (brow: .70, cheek: .73, jaw: .69, chin: .40, length: .94),
        FaceShape.oblong => (brow: .61, cheek: .64, jaw: .57, chin: .26, length: 1.12),
        FaceShape.heart => (brow: .72, cheek: .70, jaw: .47, chin: .13, length: 1.0),
        FaceShape.diamond => (brow: .54, cheek: .75, jaw: .48, chin: .15, length: 1.02),
        FaceShape.triangle => (brow: .55, cheek: .68, jaw: .71, chin: .38, length: .97),
      };
}

/// The five measures taken from a photo, all in the same unit.
class FaceMeasures {
  final double length;
  final double forehead;
  final double cheeks;
  final double jaw;
  const FaceMeasures({required this.length, required this.forehead, required this.cheeks, required this.jaw});

  bool get valid => length > 0 && forehead > 0 && cheeks > 0 && jaw > 0;

  /// Follows the usual styling guide: compare length with width first, then forehead with jaw.
  FaceShape get shape {
    final width = [forehead, cheeks, jaw].reduce(max);
    final ratio = length / width;
    final f = forehead / width;
    final j = jaw / width;
    if (j > f + .07 && j > .92) return FaceShape.triangle;
    if (ratio >= 1.58) return FaceShape.oblong;
    if (f <= .87 && j <= .80) return FaceShape.diamond;
    if (f >= j + .15 && f > .93) return FaceShape.heart;
    if (j >= .90) return FaceShape.square;
    return ratio < 1.30 ? FaceShape.round : FaceShape.oval;
  }
}
