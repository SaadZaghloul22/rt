import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'beads.dart';

/// Which bead sits on every peg.
class Pattern {
  final String id;
  String title;
  final int w, h;
  String brand;

  /// Row by row: a place in the brand's bead list, or -1 for an empty peg.
  final Int16List cells;

  /// Colours the user has finished placing.
  final Set<int> done;

  Pattern({required this.id, this.title = '', required this.w, required this.h, required this.brand, Int16List? cells, Set<int>? done})
      : cells = cells ?? (Int16List(w * h)..fillRange(0, w * h, -1)),
        done = done ?? {};

  static String freshId() => DateTime.now().microsecondsSinceEpoch.toString();

  int at(int x, int y) => cells[y * w + x];

  int get total => cells.where((c) => c >= 0).length;

  /// Beads needed of every colour, the most used first.
  List<MapEntry<int, int>> get counts {
    final n = <int, int>{};
    for (final c in cells) {
      if (c >= 0) n[c] = (n[c] ?? 0) + 1;
    }
    return n.entries.toList()..sort((a, b) => b.value != a.value ? b.value - a.value : a.key - b.key);
  }

  void flip() {
    for (var y = 0; y < h; y++) {
      final row = cells.sublist(y * w, y * w + w).reversed.toList();
      cells.setRange(y * w, y * w + w, row);
    }
  }

  /// The same picture with another brand's beads.
  void rebrand(Brand from, Brand to) {
    final map = <int, int>{};
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] >= 0) cells[i] = map.putIfAbsent(cells[i], () => to.nearestRgb(from.beads[cells[i]].rgb));
    }
    brand = to.id;
    done.clear();
  }

  /// Colours the connected area around a peg; false when nothing changes.
  bool pour(int x, int y, int colour) {
    final old = at(x, y);
    if (old == colour) return false;
    final todo = [y * w + x];
    while (todo.isNotEmpty) {
      final i = todo.removeLast();
      if (cells[i] != old) continue;
      cells[i] = colour;
      final cx = i % w;
      if (cx > 0) todo.add(i - 1);
      if (cx < w - 1) todo.add(i + 1);
      if (i >= w) todo.add(i - w);
      if (i < cells.length - w) todo.add(i + w);
    }
    return true;
  }

  Map<String, Object> toJson() => {
        'id': id,
        't': title,
        'w': w,
        'h': h,
        'b': brand,
        'c': base64Encode(cells.buffer.asUint8List(cells.offsetInBytes, cells.lengthInBytes)),
        'd': done.toList(),
      };

  static Pattern? read(Object? j, List<Brand> brands) {
    if (j is! Map) return null;
    final w = j['w'], h = j['h'], c = j['c'];
    if (w is! int || h is! int || c is! String || w < 1 || h < 1) return null;
    final brand = brands.where((b) => b.id == j['b']).firstOrNull;
    if (brand == null) return null;
    final bytes = Uint8List.fromList(base64Decode(c));
    if (bytes.length != w * h * 2) return null;
    final cells = bytes.buffer.asInt16List();
    if (cells.any((v) => v < -1 || v >= brand.beads.length)) return null;
    return Pattern(id: '${j['id']}', title: '${j['t'] ?? ''}', w: w, h: h, brand: brand.id, cells: cells, done: {
      if (j['d'] is List)
        for (final v in j['d'] as List)
          if (v is int) v,
    });
  }
}

/// A pattern that came with the app, still in plain colours.
class Ready {
  final String id;
  final List<int> rgb;
  Ready(this.id, this.rgb);

  Pattern on(Brand brand) {
    final cells = Int16List(peg * peg);
    for (var i = 0; i < cells.length; i++) {
      cells[i] = rgb[i] < 0 ? -1 : brand.nearestRgb(rgb[i]);
    }
    return Pattern(id: 'ready_$id', title: id, w: peg, h: peg, brand: brand.id, cells: cells);
  }
}

List<Ready> parseReady(String text) {
  final out = <Ready>[];
  var ink = <String, int>{};
  for (final line in text.split('\n')) {
    if (line.startsWith('# ')) {
      out.add(Ready(line.substring(2), []));
      ink = {};
    } else if (line.length == 8 && line[1] == ' ') {
      ink[line[0]] = int.parse(line.substring(2), radix: 16);
    } else if (line.length == peg) {
      out.last.rgb.addAll([for (final c in line.split('')) c == '.' ? -1 : ink[c]!]);
    }
  }
  return out;
}

Future<List<Ready>> loadReady() async => parseReady(await rootBundle.loadString('assets/data/patterns.txt'));

/// Saved patterns and the brand the user owns.
class Box extends ChangeNotifier {
  final SharedPreferences _prefs;
  final List<Brand> brands;
  final List<Ready> ready;
  final List<Pattern> mine = [];
  late String _brand;

  Box(this._prefs, this.brands, this.ready) {
    final b = _prefs.getString('brand');
    _brand = brands.any((x) => x.id == b) ? b! : brands.first.id;
    for (final id in _prefs.getStringList('mine') ?? const <String>[]) {
      try {
        final p = Pattern.read(jsonDecode(_prefs.getString('p_$id') ?? 'null'), brands);
        if (p != null) mine.add(p);
      } catch (_) {
        // A damaged pattern is skipped, the rest stay.
      }
    }
  }

  Brand get brand => brandOf(_brand);
  Brand brandOf(String id) => brands.firstWhere((b) => b.id == id, orElse: () => brands.first);

  set brand(Brand b) {
    _brand = b.id;
    _prefs.setString('brand', b.id);
    notifyListeners();
  }

  void save(Pattern p) {
    if (!mine.contains(p)) mine.insert(0, p);
    _prefs
      ..setString('p_${p.id}', jsonEncode(p.toJson()))
      ..setStringList('mine', [for (final m in mine) m.id]);
    notifyListeners();
  }

  void delete(Pattern p) {
    mine.remove(p);
    _prefs
      ..remove('p_${p.id}')
      ..setStringList('mine', [for (final m in mine) m.id]);
    notifyListeners();
  }
}
