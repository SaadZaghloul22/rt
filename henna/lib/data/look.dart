import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../art/bodies.dart';
import '../art/henna.dart';

/// Fresh paste to deep stain, black, and white henna.
const inks = [Color(0xFF5A1E10), Color(0xFF8E2F12), Color(0xFFB8501C), Color(0xFF20130F), Color(0xFFFFF6E6)];
const skins = [Color(0xFFF3D2B5), Color(0xFFE0AE85), Color(0xFFC98C62), Color(0xFF9B643F), Color(0xFF6B4129)];

/// One design: enough to draw it again exactly.
@immutable
class Look {
  final String style, body, name;
  final int seed, ink, skin;
  const Look({required this.style, required this.body, required this.seed, this.name = '', this.ink = 0, this.skin = 2});

  Look copyWith({String? style, String? body, String? name, int? seed, int? ink, int? skin}) => Look(
        style: style ?? this.style,
        body: body ?? this.body,
        name: name ?? this.name,
        seed: seed ?? this.seed,
        ink: ink ?? this.ink,
        skin: skin ?? this.skin,
      );

  /// The marks alone, without the colours.
  String get drawing => '$style|$body|$seed|${name.isNotEmpty}';

  Map<String, Object> toJson() => {'s': style, 'b': body, 'n': name, 'd': seed, 'i': ink, 'k': skin};

  static Look? read(Object? j) {
    if (j is! Map) return null;
    final s = j['s'], b = j['b'], d = j['d'];
    if (s is! String || !styles.contains(s) || b is! String || !bodyIds.contains(b) || d is! int) return null;
    int from(Object? v, int count, int otherwise) => v is int && v >= 0 && v < count ? v : otherwise;
    return Look(style: s, body: b, seed: d, name: '${j['n'] ?? ''}', ink: from(j['i'], inks.length, 0), skin: from(j['k'], skins.length, 2));
  }

  @override
  bool operator ==(Object other) => other is Look && other.drawing == drawing && other.name == name && other.ink == ink && other.skin == skin;

  @override
  int get hashCode => Object.hash(drawing, name, ink, skin);
}

/// What the user chose last, and the designs they kept.
class Shelf extends ChangeNotifier {
  final SharedPreferences _prefs;
  String name;
  int ink, skin;

  /// Empty means every style.
  String style;
  String body;
  final List<Look> kept = [];

  Shelf(this._prefs)
      : name = _prefs.getString('name') ?? '',
        ink = (_prefs.getInt('ink') ?? 0).clamp(0, inks.length - 1),
        skin = (_prefs.getInt('skin') ?? 2).clamp(0, skins.length - 1),
        style = _prefs.getString('style') ?? '',
        body = _prefs.getString('body') ?? 'hand' {
    if (!styles.contains(style)) style = '';
    if (!bodyIds.contains(body)) body = 'hand';
    for (final s in _prefs.getStringList('kept') ?? const <String>[]) {
      try {
        final look = Look.read(jsonDecode(s));
        if (look != null) kept.add(look);
      } catch (_) {
        // A damaged entry is skipped, the rest stay.
      }
    }
  }

  void choose({String? name, int? ink, int? skin, String? style, String? body}) {
    this.name = (name ?? this.name).trim();
    this.ink = ink ?? this.ink;
    this.skin = skin ?? this.skin;
    this.style = style ?? this.style;
    this.body = body ?? this.body;
    _prefs
      ..setString('name', this.name)
      ..setInt('ink', this.ink)
      ..setInt('skin', this.skin)
      ..setString('style', this.style)
      ..setString('body', this.body);
    notifyListeners();
  }

  /// The [i]-th design of the wall that starts at [from].
  Look at(int from, int i) => Look(
        style: style.isEmpty ? styles[i % styles.length] : style,
        body: body,
        seed: from + i,
        name: name,
        ink: ink,
        skin: skin,
      );

  bool has(Look look) => kept.contains(look);

  void toggle(Look look) {
    if (!kept.remove(look)) kept.insert(0, look);
    _prefs.setStringList('kept', [for (final k in kept) jsonEncode(k.toJson())]);
    notifyListeners();
  }
}
