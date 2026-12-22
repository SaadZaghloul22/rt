import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/brands.dart';
import '../ir/codes.dart';
import '../ir/ir.dart';

enum AcMode {
  cool('C', 'تبريد'),
  heat('H', 'تدفئة'),
  dry('D', 'تجفيف'),
  fan('F', 'مروحة'),
  auto('A', 'تلقائي');

  final String letter;
  final String label;
  const AcMode(this.letter, this.label);

  /// Dry, fan and auto have one fixed signal: only cooling and heating take a temperature.
  bool get hasTemp => this == cool || this == heat;
}

const fanLabels = ['تلقائي', 'هادي', 'متوسط', 'عالي'];

/// What the air conditioner was last told.
class AcState {
  final bool on;
  final AcMode mode;
  final int temp;
  final int fan;
  const AcState({this.on = false, this.mode = AcMode.cool, this.temp = 24, this.fan = 0});

  AcState copy({bool? on, AcMode? mode, int? temp, int? fan}) =>
      AcState(on: on ?? this.on, mode: mode ?? this.mode, temp: (temp ?? this.temp).clamp(16, 30), fan: fan ?? this.fan);

  String get key => '${mode.letter}${mode.hasTemp ? temp : 24}$fan';
}

/// A remote the user saved.
class SavedRemote {
  final String id;
  final Kind kind;
  final String brand;
  final String name;
  final String code;
  final AcState ac;
  const SavedRemote({required this.id, required this.kind, required this.brand, required this.name, required this.code, this.ac = const AcState()});

  SavedRemote copy({String? name, String? code, AcState? ac}) =>
      SavedRemote(id: id, kind: kind, brand: brand, name: name ?? this.name, code: code ?? this.code, ac: ac ?? this.ac);

  Map<String, dynamic> toJson() => {
        'id': id, 'kind': kind.name, 'brand': brand, 'name': name, 'code': code, //
        'on': ac.on, 'mode': ac.mode.name, 'temp': ac.temp, 'fan': ac.fan,
      };

  /// Null when the entry cannot be read any more (a code that a later version dropped).
  static SavedRemote? fromJson(Map<String, dynamic> j, Codes codes) {
    try {
      final r = SavedRemote(
        id: j['id'] as String,
        kind: Kind.values.byName(j['kind'] as String),
        brand: j['brand'] as String,
        name: j['name'] as String,
        code: j['code'] as String,
        ac: AcState(on: j['on'] == true, mode: AcMode.values.byName(j['mode'] as String), temp: j['temp'] as int, fan: j['fan'] as int),
      );
      r.kind == Kind.ac ? acOf(codes, r.code) : buttonsOf(codes, r.code);
      return r;
    } catch (e) {
      debugPrint('saved: $e');
      return null;
    }
  }
}

class Remotes extends ChangeNotifier {
  static const _key = 'remotes';
  final SharedPreferences prefs;
  final Codes codes;
  final List<SavedRemote> _all = [];
  final _turn = <String, int>{};

  Remotes(this.prefs, this.codes) {
    try {
      for (final j in jsonDecode(prefs.getString(_key) ?? '[]') as List) {
        final r = SavedRemote.fromJson(j as Map<String, dynamic>, codes);
        if (r != null) _all.add(r);
      }
    } catch (e) {
      debugPrint('saved: $e');
    }
  }

  List<SavedRemote> get all => List.unmodifiable(_all);

  SavedRemote byId(String id) => _all.firstWhere((r) => r.id == id);

  SavedRemote add(Kind kind, String brand, String code) {
    final same = _all.where((r) => r.kind == kind && r.brand == brand).length;
    final base = kind == Kind.box ? brandName(brand) : '${kind.label} ${brandName(brand)}';
    final r = SavedRemote(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      kind: kind,
      brand: brand,
      name: same == 0 ? base : '$base ${same + 1}',
      code: code,
      ac: AcState(on: kind == Kind.ac),
    );
    _all.add(r);
    _save();
    return r;
  }

  void update(SavedRemote r) {
    final i = _all.indexWhere((x) => x.id == r.id);
    if (i < 0) return;
    _all[i] = r;
    _save();
  }

  void remove(String id) {
    _all.removeWhere((r) => r.id == id);
    _save();
  }

  void _save() {
    prefs.setString(_key, jsonEncode([for (final r in _all) r.toJson()]));
    notifyListeners();
  }

  /// Sends one button; protocols that flip a bit between presses get their two forms in turn.
  Future<bool> press(String code, String button) async {
    final forms = buttonsOf(codes, code)[button];
    if (forms == null) return false;
    final turn = _turn[code] = (_turn[code] ?? 0) + 1;
    return Ir.send(codes.signal(forms[turn % forms.length]));
  }

  Future<bool> sendAc(String code, AcState state, {required bool starting}) {
    final ac = acOf(codes, code);
    return Ir.send(codes.signal(state.on ? codes.acSignal(ac, state.key, starting: starting) : ac.off));
  }
}
