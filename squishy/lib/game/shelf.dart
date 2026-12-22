import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'snacks.dart';

/// A snack in one of its looks: plain, golden or galaxy.
@immutable
class Piece {
  final Snack snack;
  final int look;
  const Piece(this.snack, this.look);

  String get key => '${snack.id}:$look';
  String get name => look == 0 ? snack.name : '${snack.name} ${looks[look].name}';

  @override
  bool operator ==(Object other) => other is Piece && other.key == key;
  @override
  int get hashCode => key.hashCode;
}

/// Points, boxes and the collection. Points come only from squeezing: nothing here is sold.
class Shelf extends ChangeNotifier {
  static const _owned = 'owned';
  static const _points = 'points';
  static const _boxes = 'boxes';
  static const _current = 'current';
  static const _total = 'total';

  final SharedPreferences prefs;
  final Random random;
  final Set<String> owned;
  int points;
  int boxes;
  int total;
  late Piece current;

  Shelf(this.prefs, [Random? random])
      : random = random ?? Random(),
        owned = {'${snacks.first.id}:0', ...?prefs.getStringList(_owned)},
        points = prefs.getInt(_points) ?? 0,
        boxes = prefs.getInt(_boxes) ?? 0,
        total = prefs.getInt(_total) ?? 0 {
    current = all.firstWhere((p) => p.key == prefs.getString(_current) && owned.contains(p.key), orElse: () => all.first);
  }

  static final List<Piece> all = [
    for (var look = 0; look < looks.length; look++)
      for (final s in snacks) Piece(s, look),
  ];

  int get price => min(50, 12 + boxes * 3);
  bool get complete => owned.length >= all.length;
  bool get canOpen => !complete && points >= price;

  void squeezed() {
    points++;
    total++;
    prefs.setInt(_points, points);
    prefs.setInt(_total, total);
    notifyListeners();
  }

  void show(Piece p) {
    if (!owned.contains(p.key)) return;
    current = p;
    prefs.setString(_current, p.key);
    notifyListeners();
  }

  /// Opens a box: always something new. Special looks appear once a few plain ones are home.
  Piece? open() {
    if (!canOpen) return null;
    points -= price;
    boxes++;
    final missing = all.where((p) => !owned.contains(p.key)).toList();
    final plain = missing.where((p) => p.look == 0).toList();
    final special = missing.where((p) => p.look != 0).toList();
    final pool = plain.isEmpty ? special : (special.isNotEmpty && owned.length >= 4 && random.nextInt(4) == 0 ? special : plain);
    final got = pool[random.nextInt(pool.length)];
    owned.add(got.key);
    prefs.setStringList(_owned, owned.toList());
    prefs.setInt(_boxes, boxes);
    prefs.setInt(_points, points);
    show(got);
    return got;
  }
}
