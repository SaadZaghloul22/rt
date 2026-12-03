import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/fx_math.dart';

/// "Tell me when 1 [from] is worth more/less than [target] [to]".
@immutable
class RateAlert {
  const RateAlert({
    required this.id,
    required this.from,
    required this.to,
    required this.above,
    required this.target,
    this.enabled = true,
    this.firedAt,
    this.firedRate,
  });

  final int id;
  final String from;
  final String to;
  final bool above;
  final double target;
  final bool enabled;
  final DateTime? firedAt;
  final double? firedRate;

  bool hits(double r) => above ? r >= target : r <= target;

  RateAlert copyWith({bool? enabled, DateTime? firedAt, double? firedRate, bool clearFired = false}) => RateAlert(
        id: id,
        from: from,
        to: to,
        above: above,
        target: target,
        enabled: enabled ?? this.enabled,
        firedAt: clearFired ? null : firedAt ?? this.firedAt,
        firedRate: clearFired ? null : firedRate ?? this.firedRate,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'from': from,
        'to': to,
        'above': above,
        'target': target,
        'enabled': enabled,
        'firedAt': firedAt?.toIso8601String(),
        'firedRate': firedRate,
      };

  static RateAlert? fromJson(Object? o) {
    if (o is! Map) return null;
    final t = (o['target'] as num?)?.toDouble();
    final f = o['from'], to = o['to'];
    if (t == null || t <= 0 || f is! String || to is! String || f == to) return null;
    return RateAlert(
      id: (o['id'] as num?)?.toInt() ?? 0,
      from: f,
      to: to,
      above: o['above'] != false,
      target: t,
      enabled: o['enabled'] != false,
      firedAt: DateTime.tryParse('${o['firedAt']}'),
      firedRate: (o['firedRate'] as num?)?.toDouble(),
    );
  }
}

class AlertStore {
  AlertStore(this.prefs);
  final SharedPreferences prefs;
  static const key = 'fx_alerts_v1';

  List<RateAlert> load() {
    try {
      final raw = prefs.getString(key);
      if (raw == null) return [];
      return (jsonDecode(raw) as List).map(RateAlert.fromJson).whereType<RateAlert>().toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<RateAlert> list) => prefs.setString(key, jsonEncode(list.map((a) => a.toJson()).toList()));
}

/// Pure check used by the app and the background worker: alerts whose condition is met
/// fire once and are switched off.
({List<RateAlert> fired, List<RateAlert> updated}) evaluateAlerts(
  List<RateAlert> alerts,
  Map<String, double> rates, {
  DateTime? now,
}) {
  final fired = <RateAlert>[];
  final updated = <RateAlert>[];
  for (final a in alerts) {
    final r = a.enabled ? rate(a.from, a.to, rates) : null;
    if (r != null && a.hits(r)) {
      final f = a.copyWith(enabled: false, firedAt: now ?? DateTime.now(), firedRate: r);
      fired.add(f);
      updated.add(f);
    } else {
      updated.add(a);
    }
  }
  return (fired: fired, updated: updated);
}

class AlertController extends ChangeNotifier {
  AlertController(SharedPreferences prefs) : _store = AlertStore(prefs) {
    _alerts = _store.load();
  }

  final AlertStore _store;
  late List<RateAlert> _alerts;

  List<RateAlert> get alerts => List.unmodifiable(_alerts);
  bool get anyEnabled => _alerts.any((a) => a.enabled);

  Future<void> reload() async {
    await _store.prefs.reload();
    _alerts = _store.load();
    notifyListeners();
  }

  Future<void> add({required String from, required String to, required bool above, required double target}) async {
    final id = _alerts.fold<int>(0, (m, a) => a.id > m ? a.id : m) + 1;
    _alerts = [..._alerts, RateAlert(id: id, from: from, to: to, above: above, target: target)];
    await _store.save(_alerts);
    notifyListeners();
  }

  Future<void> remove(int id) async {
    _alerts = _alerts.where((a) => a.id != id).toList();
    await _store.save(_alerts);
    notifyListeners();
  }

  Future<void> toggle(int id, bool on) async {
    _alerts = [for (final a in _alerts) a.id == id ? a.copyWith(enabled: on, clearFired: on) : a];
    await _store.save(_alerts);
    notifyListeners();
  }

  Future<List<RateAlert>> check(Map<String, double> rates) async {
    final r = evaluateAlerts(_alerts, rates);
    if (r.fired.isEmpty) return const [];
    _alerts = r.updated;
    await _store.save(_alerts);
    notifyListeners();
    return r.fired;
  }
}
