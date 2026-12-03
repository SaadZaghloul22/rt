import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/format.dart';
import '../core/fx_math.dart';
import '../data/currencies.dart';
import '../state/app_state.dart';

/// Home-screen widget data for the pair chosen in the converter: the rate, its
/// inverse and the change since the previous day in the daily log.
/// Widget texts go to shared preferences ("flutter.w_*", read by FxWidgetProvider.kt);
/// the app then asks for a redraw. From the background worker the widget picks the
/// new data up on its own periodic update.
class WidgetSync {
  WidgetSync._();
  static const _channel = MethodChannel('fx/widget');

  static String _pct(double v) => '${v > 0 ? '+' : v < 0 ? '−' : ''}${v.abs().toStringAsFixed(2)}%';

  /// Keys read by FxWidgetProvider.kt; null when the pair has no rate.
  static Map<String, String>? data({
    required String from,
    required String to,
    required Rates rates,
    required String lang,
    List<Day> history = const [],
  }) {
    final r = rate(from, to, rates.values);
    if (r == null) return null;
    double? change;
    final today = DateTime(rates.updatedAt.year, rates.updatedAt.month, rates.updatedAt.day);
    for (var i = history.length - 1; i >= 0; i--) {
      if (history[i].day.isBefore(today)) {
        final prev = rate(from, to, history[i].fx);
        if (prev != null && prev > 0) change = (r / prev - 1) * 100;
        break;
      }
    }
    final inv = rate(to, from, rates.values);
    return {
      'w_pair': '${curOf(from).flag} $from  →  ${curOf(to).flag} $to',
      'w_label': '1 $from =',
      'w_rate': '${fmtRate(r)} $to',
      'w_inv': inv == null ? '' : '1 $to = ${fmtRate(inv)} $from',
      'w_change': change == null ? '' : _pct(change),
      'w_dir': change == null || change.abs() < 0.005 ? 'flat' : (change > 0 ? 'up' : 'down'),
      'w_time': DateFormat(lang == 'ar' ? 'd MMM، h:mm a' : 'd MMM, h:mm a', lang).format(rates.updatedAt.toLocal()),
    };
  }

  static Future<void> push(Map<String, String>? d) async {
    if (d == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final e in d.entries) {
        await prefs.setString(e.key, e.value);
      }
    } catch (e) {
      debugPrint('widget data: $e');
      return;
    }
    try {
      await _channel.invokeMethod<void>('update');
    } catch (_) {
      // background isolate or tests: the widget refreshes on its own
    }
  }

  /// Same data, built in the background worker from what the app saved.
  static Future<void> pushFromPrefs(SharedPreferences prefs, Rates rates, String lang) async {
    final from = prefs.getString('from') ?? 'SAR';
    final to = prefs.getString('to') ?? (from == 'EGP' ? 'SAR' : 'EGP');
    var history = const <Day>[];
    final raw = prefs.getString('hist_v1');
    if (raw != null) {
      try {
        history = RatesService.parseHistory(raw);
      } catch (_) {}
    }
    await push(data(from: from, to: to, rates: rates, lang: lang, history: history));
  }
}
