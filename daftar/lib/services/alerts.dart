import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/format.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../state/ledger.dart';
import 'messages.dart';

/// One notification: everything about payment days that belongs to the morning of [at].
typedef Alert = ({DateTime at, String title, String body});

/// What to tell the owner and when: the day before a payment day, on the day, and three days later
/// while it is still unpaid. One notification a day at most, whatever the number of accounts.
List<Alert> planAlerts(List<Customer> accounts, Messages msgs, {required DateTime now, required int minutes, bool private = false, int most = 60}) {
  final lang = msgs.lang, days = <DateTime, List<String>>{};
  for (final c in accounts) {
    final due = c.dueDate;
    if (due == null || !c.owes) continue;
    for (final (shift, key) in const [(-1, 'al_before'), (0, 'al_day'), (3, 'al_late')]) {
      final at = DateTime(due.year, due.month, due.day + shift, minutes ~/ 60, minutes % 60);
      if (!at.isAfter(now)) continue;
      (days[at] ??= []).add(tx(lang, sided(key, c.side.isSupplier), {'name': c.name, 'v': msgs.owedText(c)}));
    }
  }
  const shown = 6;
  return [
    for (final at in (days.keys.toList()..sort()).take(most))
      () {
        final l = days[at]!;
        return (
          at: at,
          title: l.length == 1 ? tx(lang, 'al_title') : tx(lang, 'al_title_n', {'n': l.length}),
          body: private
              ? tx(lang, 'al_hidden')
              : [...l.take(shown), if (l.length > shown) tx(lang, 'al_more', {'n': l.length - shown})].join('\n'),
        );
      }(),
  ];
}

/// The phone's side of alerts; tests put their own in [alertsPhone].
abstract class AlertsPhone {
  /// Asks for permission where the phone needs it.
  Future<bool> allow();

  /// Replaces everything scheduled before.
  Future<void> schedule(List<Alert> alerts, String channel);
}

AlertsPhone alertsPhone = _Notifications();

/// Scheduled by Android itself, so they come with the app closed and after a restart.
/// Inexact on purpose: no exact-alarm permission.
class _Notifications implements AlertsPhone {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  static const _firstId = 4100;

  Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Riyadh'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_daftar')),
    );
    _ready = true;
  }

  @override
  Future<bool> allow() async {
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? true;
  }

  @override
  Future<void> schedule(List<Alert> alerts, String channel) async {
    await _init();
    for (final p in await _plugin.pendingNotificationRequests()) {
      await _plugin.cancel(id: p.id);
    }
    for (final (i, a) in alerts.indexed) {
      final t = a.at;
      await _plugin.zonedSchedule(
        id: _firstId + i,
        title: a.title,
        body: a.body,
        scheduledDate: tz.TZDateTime(tz.local, t.year, t.month, t.day, t.hour, t.minute),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'payment_days',
            channel,
            importance: Importance.high,
            priority: Priority.high,
            color: const Color(0xFF1E4E8C),
            visibility: NotificationVisibility.private,
            styleInformation: BigTextStyleInformation(a.body),
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}

/// Keeps the scheduled alerts in step with the book: after every change, and when the settings change.
class AlertsKeeper {
  AlertsKeeper(this.app, this.ledger, {this.wait = const Duration(seconds: 1)}) {
    app.addListener(_soon);
    ledger.addListener(_soon);
    _soon();
  }

  final AppState app;
  final Ledger ledger;
  final Duration wait;
  Timer? _timer;
  List<Alert>? _last;
  bool _busy = false, _again = false;

  void _soon() {
    _timer?.cancel();
    _timer = Timer(wait, sync);
  }

  Future<void> sync({DateTime? now}) async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      // Never decided and never scheduled: leave the phone alone.
      if (app.alerts == null) return;
      final plan = app.alerts!
          ? planAlerts(
              await ledger.db.withDue(),
              Messages(lang: app.lang, shop: app.shop, symbol: app.symbol, decimals: app.decimals),
              now: now ?? DateTime.now(),
              minutes: app.alertAt,
              private: app.pinOn,
            )
          : const <Alert>[];
      if (_last != null && listEquals(_last, plan)) return;
      await alertsPhone.schedule(plan, tx(app.lang, 'al_channel'));
      _last = plan;
    } catch (e) {
      debugPrint('alerts: $e');
    } finally {
      _busy = false;
      if (_again) {
        _again = false;
        _soon();
      }
    }
  }

  void dispose() {
    _timer?.cancel();
    app.removeListener(_soon);
    ledger.removeListener(_soon);
  }
}

/// Turns alerts on, asking the phone for permission. False when the owner refused.
Future<bool> allowAlerts(AppState app) async {
  var ok = false;
  try {
    ok = await alertsPhone.allow();
  } catch (e) {
    debugPrint('alerts: $e');
  }
  await app.setAlerts(ok);
  return ok;
}

/// After a payment day was set: the first time, asks for permission; then says when the phone will alert.
Future<String?> dueNotice(AppState app, int due) async {
  final on = app.alerts ?? await allowAlerts(app);
  return on ? tx(app.lang, 'due_saved', {'d': dateText(DateTime.fromMillisecondsSinceEpoch(due), app.lang)}) : null;
}
