import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../data/beads.dart';
import '../data/pattern.dart';

/// A decoded photo in plain pixels.
class Photo {
  final Uint8List rgba;
  final int width, height;
  final ui.Image image;
  const Photo(this.rgba, this.width, this.height, this.image);

  static Future<Photo> open(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecWithSize(buffer, getTargetSize: (w, h) {
      final k = min(1.0, 1100 / max(w, h));
      return ui.TargetImageSize(width: max(1, (w * k).round()), height: max(1, (h * k).round()));
    });
    final image = (await codec.getNextFrame()).image;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    return Photo(data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), image.width, image.height, image);
  }
}

class Options {
  final int w, h, colours;
  final double contrast;
  final bool soft, crisp, cut;
  const Options({required this.w, required this.h, this.colours = 18, this.contrast = 1.12, this.soft = false, this.crisp = false, this.cut = false});
}

/// Chooses a bead for every peg. [crop] is the part of the photo that fills the boards, in photo pixels.
Pattern convert(Photo photo, ui.Rect crop, Brand brand, Options o) {
  final n = o.w * o.h;
  final labs = List<List<double>?>.filled(n, null);
  for (var y = 0; y < o.h; y++) {
    for (var x = 0; x < o.w; x++) {
      labs[y * o.w + x] = _cell(photo, crop, x, y, o);
    }
  }
  if (o.cut) _cut(labs, o.w, o.h);
  final pattern = Pattern(id: Pattern.freshId(), w: o.w, h: o.h, brand: brand.id);

  // Every peg gets its closest bead, then rare colours give way until few enough are left.
  final near = <int, int>{};
  int closest(List<double> lab) => near.putIfAbsent((lab[0] * 1.2).round() * 90000 + (lab[1] + 150).round() * 300 + (lab[2] + 150).round(), () => brand.nearest(lab));
  final used = <int, int>{};
  for (final lab in labs) {
    if (lab != null) used.update(closest(lab), (v) => v + 1, ifAbsent: () => 1);
  }
  final palette = _fewer(used, brand, o.colours);
  final among = <int, int>{};
  int choose(List<double> lab) => among.putIfAbsent((lab[0] * 1.2).round() * 90000 + (lab[1] + 150).round() * 300 + (lab[2] + 150).round(), () => brand.nearest(lab, palette));

  for (var y = 0; y < o.h; y++) {
    for (var x = 0; x < o.w; x++) {
      final lab = labs[y * o.w + x];
      if (lab == null) continue;
      final c = choose(lab);
      pattern.cells[y * o.w + x] = c;
      if (!o.soft) continue;
      // Hand the leftover difference to the neighbours, so mixed beads read as one shade from afar.
      final b = brand.beads[c].lab;
      for (final (dx, dy, k) in const [(1, 0, 7 / 16), (-1, 1, 3 / 16), (0, 1, 5 / 16), (1, 1, 1 / 16)]) {
        final nx = x + dx, ny = y + dy;
        if (nx < 0 || nx >= o.w || ny >= o.h) continue;
        final t = labs[ny * o.w + nx];
        if (t == null) continue;
        for (var i = 0; i < 3; i++) {
          t[i] += (lab[i] - b[i]) * k * .85;
        }
      }
    }
  }
  return pattern;
}

/// The colour of the photo under one peg, or null where the photo is see-through or missing.
List<double>? _cell(Photo p, ui.Rect crop, int x, int y, Options o) {
  final x0 = crop.left + crop.width * x / o.w, x1 = crop.left + crop.width * (x + 1) / o.w;
  final y0 = crop.top + crop.height * y / o.h, y1 = crop.top + crop.height * (y + 1) / o.h;
  final ax = x0.floor(), bx = max(ax + 1, x1.ceil()), ay = y0.floor(), by = max(ay + 1, y1.ceil());
  // Never more than about 14 x 14 looks per peg: enough for a true average, quick on large crops.
  final sx = max(1, (bx - ax) ~/ 14), sy = max(1, (by - ay) ~/ 14);
  var r = 0.0, g = 0.0, b = 0.0, seen = 0, all = 0;
  final bins = o.crisp ? <int, List<double>>{} : null;
  for (var py = ay; py < by; py += sy) {
    for (var px = ax; px < bx; px += sx) {
      all++;
      if (px < 0 || py < 0 || px >= p.width || py >= p.height) continue;
      final i = (py * p.width + px) * 4;
      if (p.rgba[i + 3] < 128) continue;
      final lr = linear(p.rgba[i]), lg = linear(p.rgba[i + 1]), lb = linear(p.rgba[i + 2]);
      seen++;
      r += lr;
      g += lg;
      b += lb;
      if (bins != null) {
        final bin = bins.putIfAbsent((p.rgba[i] >> 5) << 6 | (p.rgba[i + 1] >> 5) << 3 | (p.rgba[i + 2] >> 5), () => [0, 0, 0, 0]);
        bin[0] += lr;
        bin[1] += lg;
        bin[2] += lb;
        bin[3]++;
      }
    }
  }
  if (seen * 2 < all) return null;
  var k = seen.toDouble();
  if (bins != null) {
    final top = bins.values.reduce((a, c) => c[3] > a[3] ? c : a);
    (r, g, b, k) = (top[0], top[1], top[2], top[3]);
  }
  final lab = labOf(r / k, g / k, b / k);
  // Beads look duller than a photo, so colours get a little push.
  return [(50 + (lab[0] - 50) * o.contrast).clamp(0.0, 100.0), lab[1] * (1 + (o.contrast - 1) * .9), lab[2] * (1 + (o.contrast - 1) * .9)];
}

/// Empties everything that looks like the edge of the picture and is connected to it.
void _cut(List<List<double>?> labs, int w, int h) {
  final edge = [for (var x = 0; x < w; x++) ...[x, (h - 1) * w + x], for (var y = 1; y < h - 1; y++) ...[y * w, y * w + w - 1]];
  final todo = <(int, List<double>)>[for (final i in edge) if (labs[i] != null) (i, labs[i]!)];
  final gone = <int>{};
  // Only the two commonest edge colours start a cut, so a subject touching the edge survives.
  final groups = <List<double>, int>{};
  for (final (_, lab) in todo) {
    final known = groups.keys.where((g) => apart(g, lab) < 9).firstOrNull;
    groups[known ?? lab] = (groups[known ?? lab] ?? 0) + 1;
  }
  final main = (groups.entries.toList()..sort((a, b) => b.value - a.value)).take(2).where((e) => e.value > edge.length * .16).map((e) => e.key).toList();
  todo.removeWhere((t) => !main.any((g) => apart(g, t.$2) < 9));
  while (todo.isNotEmpty) {
    final (i, from) = todo.removeLast();
    final lab = labs[i];
    if (lab == null || gone.contains(i) || (apart(lab, from) > 5 && !main.any((g) => apart(g, lab) < 10))) continue;
    gone.add(i);
    final x = i % w;
    if (x > 0) todo.add((i - 1, lab));
    if (x < w - 1) todo.add((i + 1, lab));
    if (i >= w) todo.add((i - w, lab));
    if (i < labs.length - w) todo.add((i + w, lab));
  }
  if (gone.length > labs.length * .97) return;
  for (final i in gone) {
    labs[i] = null;
  }
}

/// Merges the colour that is missed the least into its nearest neighbour until [limit] are left.
List<int> _fewer(Map<int, int> used, Brand brand, int limit) {
  final count = Map.of(used);
  final keys = count.keys.toList();
  final far = {for (final a in keys) a: {for (final b in keys) if (a != b) b: apart(brand.beads[a].lab, brand.beads[b].lab)}};
  while (count.length > max(1, limit)) {
    var gone = -1, into = -1;
    var least = double.infinity;
    for (final a in count.keys) {
      for (final b in count.keys) {
        if (a == b) continue;
        final d = far[a]![b]!;
        final cost = count[a]! * d * d;
        if (cost < least) {
          least = cost;
          gone = a;
          into = b;
        }
      }
    }
    count[into] = count[into]! + count[gone]!;
    count.remove(gone);
  }
  return count.keys.toList();
}

/// Draws a word [tall] beads high in [ink], with a border around the letters.
Future<Pattern> lettering(ui.Picture Function(double size) draw, ui.Size Function(double size) measure, Brand brand, {required int tall, required int ink, int? border}) async {
  const zoom = 8;
  final room = border == null ? 0 : 1;
  final size = tall * zoom.toDouble();
  final box = measure(size);
  final w = max(1, box.width.ceil()), h = max(1, box.height.ceil());
  final image = await draw(size).toImage(w, h);
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  image.dispose();
  bool dark(int x, int y) => data.getUint8((y * w + x) * 4 + 3) > 110;

  // Trim to the ink, then ask every peg whether most of it is covered.
  var x0 = w, x1 = -1, y0 = h, y1 = -1;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (!dark(x, y)) continue;
      x0 = min(x0, x);
      x1 = max(x1, x);
      y0 = min(y0, y);
      y1 = max(y1, y);
    }
  }
  if (x1 < 0) return Pattern(id: Pattern.freshId(), w: peg, h: peg, brand: brand.id);
  final step = (y1 - y0 + 1) / (tall - 2 * room);
  final cols = min(peg * 5 - 2 * room, max(1, ((x1 - x0 + 1) / step).ceil())), rows = tall - 2 * room;
  final gw = cols + 2 * room, gh = rows + 2 * room;
  final cells = Int16List(gw * gh)..fillRange(0, gw * gh, -1);
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      var hit = 0, all = 0;
      for (var y = (y0 + r * step).floor(); y < y0 + (r + 1) * step; y++) {
        for (var x = (x0 + c * step).floor(); x < x0 + (c + 1) * step; x++) {
          all++;
          if (x < w && y < h && dark(x, y)) hit++;
        }
      }
      if (hit * 100 > all * 42) cells[(r + room) * gw + c + room] = ink;
    }
  }
  if (border != null) {
    // Everything within one peg of a letter, corners too, so the word irons into one piece.
    final letters = {for (var i = 0; i < cells.length; i++) if (cells[i] == ink) i};
    for (final i in letters) {
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final x = i % gw + dx, y = i ~/ gw + dy;
          if (x >= 0 && x < gw && y >= 0 && y < gh && cells[y * gw + x] == -1) cells[y * gw + x] = border;
        }
      }
    }
  }
  return Pattern(id: Pattern.freshId(), w: gw, h: gh, brand: brand.id, cells: cells);
}
