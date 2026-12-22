import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../data/bio.dart';
import '../data/words.dart';
import 'ornaments.dart';
import 'pen.dart';

enum Plan { classic, centre, twin, side }

/// One look of the page.
class Design {
  final String ornament;
  final int seed;
  final Plan plan;
  final Color paper, ink, accent, deco;

  /// Room the decoration needs: sides, top, bottom.
  final double side, top, bottom;
  const Design(this.ornament, this.seed, this.plan, this.paper, this.accent, {Color? deco, this.ink = const Color(0xFF23262B), this.side = 44, this.top = 40, this.bottom = 38}) : deco = deco ?? accent;
}

const designs = [
  Design('corners', 3, Plan.centre, Color(0xFFFFFDF6), Color(0xFF1B6049), deco: Color(0xFF2B7D62), side: 52, top: 42, bottom: 80),
  Design('roses', 3, Plan.classic, Color(0xFFFFF9F8), Color(0xFFA83E59), deco: Color(0xFFE3A5B3), side: 46, top: 48, bottom: 66),
  Design('arch', 5, Plan.centre, Color(0xFFFFFCF2), Color(0xFF7B5A12), deco: Color(0xFFB08A34), side: 62, top: 70, bottom: 62),
  Design('tiles', 1, Plan.twin, Color(0xFFFFFFFF), Color(0xFF27406F), side: 58, top: 56, bottom: 54),
  Design('side', 7, Plan.side, Color(0xFFFFFEFB), Color(0xFF0F5A4A), deco: Color(0xFF3F8E7B), side: 28, top: 34, bottom: 30),
  Design('bands', 2, Plan.classic, Color(0xFFFFFAF1), Color(0xFF7A2E1D), deco: Color(0xFFA9512F), side: 48, top: 64, bottom: 60),
  Design('garden', 4, Plan.centre, Color(0xFFFAFDF8), Color(0xFF2F6B4C), deco: Color(0xFF7DAE8C), side: 74, top: 36, bottom: 36),
  Design('paisley', 1, Plan.twin, Color(0xFFFDFAFF), Color(0xFF61376D), deco: Color(0xFF9B74A8), side: 46, top: 40, bottom: 40),
  Design('corners', 9, Plan.centre, Color(0xFF10342B), Color(0xFFE8C56B), deco: Color(0xFFC9A24A), ink: Color(0xFFF6EFDC), side: 52, top: 44, bottom: 80),
  Design('lotus', 1, Plan.classic, Color(0xFFFFF9F1), Color(0xFF9A5418), deco: Color(0xFFC98445), side: 46, top: 92, bottom: 88),
  Design('side', 12, Plan.side, Color(0xFFFFFDFC), Color(0xFF6E2036), deco: Color(0xFFA85A70), side: 28, top: 34, bottom: 30),
  Design('roses', 11, Plan.twin, Color(0xFFF8FBFF), Color(0xFF2C5C94), deco: Color(0xFFA4C0E0), side: 46, top: 48, bottom: 66),
  Design('line', 1, Plan.classic, Color(0xFFFFFFFF), Color(0xFF3A3F47), side: 48, top: 44, bottom: 44),
];

/// Letters differ a lot between scripts: Nastaliq needs tall lines, Bengali a little room.
class Script {
  final String family;
  final double size, height;
  const Script(this.family, this.size, this.height);

  static Script of(String lang) => switch (lang) {
        'ur' => const Script('Nastaliq', 11.6, 1.86),
        'bn' => const Script('Siliguri', 12, 1.5),
        'hi' => const Script('Hind', 12.2, 1.5),
        _ => const Script('Cairo', 11.4, 1.5),
      };
}

/// The biodata on an A4 sheet of 595 x 842 units. The page shrinks its text until everything fits.
class Paper extends StatelessWidget {
  final Bio bio;
  final Uint8List? photo;

  /// The day ages are counted on; today unless a test says otherwise.
  final DateTime? now;
  const Paper({super.key, required this.bio, this.photo, this.now});

  static const size = Size(pageW, pageH);

  /// The Urdu font keeps all its weights in one file and needs the axis named.
  static const _bold = TextStyle(fontWeight: FontWeight.w700, fontVariations: [FontVariation('wght', 700)]);

  Design get design => designs[bio.design % designs.length];

  @override
  Widget build(BuildContext context) {
    final d = design;
    final s = Script.of(bio.lang);
    final rtl = bio.lang == 'ur' || bio.lang == 'ar';
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: MediaQuery.withNoTextScaling(
        child: SizedBox.fromSize(
          size: size,
          child: ColoredBox(
            color: d.paper,
            child: DefaultTextStyle(
              style: TextStyle(fontFamily: s.family, fontFamilyFallback: const ['Cairo', 'Siliguri', 'Hind'], fontSize: s.size, height: s.height, color: d.ink, fontWeight: FontWeight.w400, fontVariations: const [FontVariation('wght', 500)]),
              child: CustomPaint(
                painter: d.plan == Plan.side ? null : _OrnamentPainter(d, rtl),
                child: d.plan == Plan.side ? _side(d, s) : Padding(padding: EdgeInsets.fromLTRB(d.side, d.top, d.side, d.bottom), child: FitPage(child: _body(d, s))),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<String> get _filled => [
        for (final k in sections.keys)
          if (freeText.contains(k) ? bio[k].isNotEmpty : bio.linesOf(k).isNotEmpty) k,
      ];

  Widget _body(Design d, Script s) {
    final title = _title(d, s);
    return switch (d.plan) {
      Plan.classic => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (bio.bismillah) _bismillah(d),
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, _name(d, s, 25, TextAlign.start), _facts(d)])),
            if (photo != null) Padding(padding: const EdgeInsetsDirectional.only(start: 16), child: _picture(d, 112, 140, BorderRadius.circular(12))),
          ]),
          const SizedBox(height: 6),
          for (final k in _filled) _section(k, d, s),
        ]),
      Plan.twin => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (bio.bismillah) _bismillah(d),
          Center(child: title),
          if (photo != null) Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: _picture(d, 104, 104, BorderRadius.circular(52)))),
          _name(d, s, 25, TextAlign.center),
          const SizedBox(height: 4),
          _halves(d, s),
          for (final k in _filled.where(freeText.contains)) _section(k, d, s),
          if (_filled.contains('contact')) _section('contact', d, s),
        ]),
      _ => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (bio.bismillah) _bismillah(d),
          Center(child: title),
          if (photo != null) Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: _picture(d, 116, 116, BorderRadius.circular(58)))),
          _name(d, s, 27, TextAlign.center),
          const SizedBox(height: 4),
          for (final k in _filled) _section(k, d, s),
        ]),
    };
  }

  /// Two columns with about the same number of lines.
  Widget _halves(Design d, Script s) {
    final keys = [for (final k in _filled) if (!freeText.contains(k) && k != 'contact') k];
    int weight(String k) => bio.linesOf(k).length + 2;
    final all = keys.fold(0, (n, k) => n + weight(k));
    var used = 0;
    final first = <String>[], second = <String>[];
    for (final k in keys) {
      if (first.isEmpty || used + weight(k) / 2 <= all / 2) {
        first.add(k);
        used += weight(k);
      } else {
        second.add(k);
      }
    }
    Widget column(List<String> ks) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final k in ks) _section(k, d, s, narrow: true)]);
    if (second.isEmpty) return column(first);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: column(first)), const SizedBox(width: 24), Expanded(child: column(second))]);
  }

  Widget _side(Design d, Script s) {
    const wide = 206.0;
    const aside = ['contact', 'deen'];
    final light = Color.lerp(d.accent, Colors.white, .86)!;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        width: wide,
        child: ColoredBox(
          color: d.accent,
          child: CustomPaint(
            painter: _WheelPainter(d.deco, d.seed),
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, d.top, 20, d.bottom),
              child: FitPage(
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: light),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (photo != null)
                      Center(child: _picture(d, 142, 172, const BorderRadius.vertical(top: Radius.circular(71), bottom: Radius.circular(12)), edge: light))
                    else
                      const SizedBox(height: 40),
                    const SizedBox(height: 14),
                    _name(d, s, 23, TextAlign.center, color: Colors.white),
                    Center(child: _facts(d, color: light, centre: true)),
                    for (final k in _filled.where(aside.contains)) _section(k, d, s, narrow: true, stacked: true, head: Colors.white, tone: Color.lerp(d.accent, Colors.white, .62)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
      Expanded(
        child: Padding(
          padding: EdgeInsets.fromLTRB(d.side, d.top, d.side, d.bottom),
          child: FitPage(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (bio.bismillah) _bismillah(d),
              Center(child: _title(d, s)),
              for (final k in _filled.where((k) => !aside.contains(k))) _section(k, d, s),
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _bismillah(Design d) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Text('بسم الله الرحمن الرحيم', textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Ruqaa', fontSize: 17, height: 1.5, color: d.accent)),
      );

  Widget _title(Design d, Script s) => Text(
        bio['title'].isNotEmpty ? bio['title'] : labels[bio.lang]!['title']!,
        style: _bold.copyWith(fontSize: s.size * 1.2, height: s.height * .95, letterSpacing: bio.lang == 'en' || bio.lang == 'id' ? 1.2 : 0, color: d.accent),
      );

  Widget _name(Design d, Script s, double size, TextAlign align, {Color? color}) => Text(
        bio['name'],
        textAlign: align,
        style: _bold.copyWith(fontSize: s.family == 'Nastaliq' ? size * .92 : size, height: s.family == 'Nastaliq' ? 1.9 : 1.3, color: color ?? d.accent),
      );

  /// Age, city and work in one line under the name.
  Widget _facts(Design d, {Color? color, bool centre = false}) {
    final age = bio.age(now);
    final all = [if (age != null) labels[bio.lang]!['years']!.replaceAll('{n}', '$age'), bio['city'], bio['job']].where((x) => x.isNotEmpty);
    return Text(all.join('  •  '), textAlign: centre ? TextAlign.center : TextAlign.start, style: TextStyle(color: color ?? d.ink.withValues(alpha: .82)));
  }

  Widget _section(String key, Design d, Script s, {bool narrow = false, bool stacked = false, Color? head, Color? tone}) {
    final lines = bio.linesOf(key);
    final quiet = _bold.copyWith(color: tone ?? Color.lerp(d.accent, d.ink, .25));
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          margin: const EdgeInsets.only(bottom: 3),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: (head ?? d.deco).withValues(alpha: .6)))),
          child: Text(labels[bio.lang]!['s_$key']!, style: _bold.copyWith(fontSize: s.size * 1.16, color: head ?? d.accent)),
        ),
        if (freeText.contains(key)) Text(bio[key]),
        for (final l in lines)
          stacked
              ? Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (l.label.isNotEmpty) Text(l.label, style: quiet.copyWith(fontSize: s.size * .9)),
                    _value(l.value),
                  ]),
                )
              : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (l.label.isNotEmpty) ...[
                    Expanded(flex: narrow ? 42 : 34, child: Text(l.label, style: quiet)),
                    const SizedBox(width: 8),
                  ],
                  Expanded(flex: narrow ? 58 : 66, child: _value(l.value)),
                ]),
      ]),
    );
  }

  /// Phone numbers, heights and blood groups keep their order on an Urdu or Arabic page.
  Widget _value(String text) {
    final rtl = bio.lang == 'ur' || bio.lang == 'ar';
    if (!rtl || RegExp('[\u0590-\u08FF]').hasMatch(text)) return Text(text);
    return Text(text, textDirection: TextDirection.ltr, textAlign: TextAlign.right);
  }

  Widget _picture(Design d, double w, double h, BorderRadius shape, {Color? edge}) => Container(
        width: w,
        height: h,
        padding: const EdgeInsets.all(3.5),
        decoration: BoxDecoration(color: d.paper, borderRadius: shape + BorderRadius.circular(3.5), border: Border.all(color: edge ?? d.deco, width: 1.4)),
        child: ClipRRect(borderRadius: shape, child: Image.memory(photo!, fit: BoxFit.cover, alignment: const Alignment(0, -.5), gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox())),
      );
}

final _drawn = <String, Pen>{};

void _paintPen(Canvas canvas, Pen pen, Color color, Rect area) {
  canvas.saveLayer(area, Paint());
  final fill = Paint(), line = Paint()..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
  for (final s in pen.stages) {
    for (final m in s.marks) {
      final p = m.width == 0 ? fill : (line..strokeWidth = m.width);
      p
        ..color = color
        ..blendMode = m.gap ? BlendMode.clear : BlendMode.srcOver;
      canvas.drawPath(m.path, p);
    }
  }
  canvas.restore();
}

class _OrnamentPainter extends CustomPainter {
  final Design design;
  final bool rtl;
  _OrnamentPainter(this.design, this.rtl);

  @override
  void paint(Canvas canvas, Size size) {
    final pen = _drawn.putIfAbsent('${design.ornament}${design.seed}', () => ornament(design.ornament, design.seed));
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    _paintPen(canvas, pen, design.deco, Offset.zero & size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OrnamentPainter old) => old.design != design || old.rtl != rtl;
}

/// Half a wheel of petals at both ends of the coloured column.
class _WheelPainter extends CustomPainter {
  final Color color;
  final int seed;
  _WheelPainter(this.color, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final pen = _drawn.putIfAbsent('wheel$seed${size.width}', () {
      final p = Pen(randFor(seed));
      p.at(size.width / 2, -30, 0, 1, () => mandala(p, 150, false, false));
      p.at(size.width / 2, size.height + 20, 0, 1, () => mandala(p, 130, false, false));
      return p;
    });
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _paintPen(canvas, pen, color.withValues(alpha: .55), Offset.zero & size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.color != color || old.seed != seed;
}

/// Lays its child out as large as the sheet allows: big for a few lines, smaller for many.
class FitPage extends SingleChildRenderObjectWidget {
  const FitPage({super.key, super.child});

  @override
  RenderFit createRenderObject(BuildContext context) => RenderFit();
}

class RenderFit extends RenderProxyBox {
  static const largest = 1.24, smallest = .42;
  double scale = 1;

  @override
  void performLayout() {
    size = constraints.biggest;
    scale = largest;
    while (true) {
      final w = size.width / scale;
      child!.layout(BoxConstraints.tightFor(width: w), parentUsesSize: true);
      if (child!.size.height * scale <= size.height || scale <= smallest) break;
      scale -= .02;
    }
  }

  Matrix4 get _transform => Matrix4.diagonal3Values(scale, scale, 1)..setTranslationRaw(0, max(0, (size.height - child!.size.height * scale) * .3), 0);

  @override
  void paint(PaintingContext context, Offset offset) {
    layer = context.pushTransform(needsCompositing, offset, _transform, super.paint, oldLayer: layer is TransformLayer ? layer as TransformLayer : null);
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) => transform.multiply(_transform);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => false;
}

/// Turns the page behind [key] into raw pixels, [ratio] times its size.
Future<ui.Image?> grab(GlobalKey key, double ratio) async {
  final box = key.currentContext?.findRenderObject();
  return box is RenderRepaintBoundary ? box.toImage(pixelRatio: ratio) : null;
}
