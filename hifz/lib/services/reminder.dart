import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// One notification a day, each with that day's number of verses to review. The next [days] days are scheduled
/// one by one (so every day can carry its own text) and re-armed on every app start.
/// Inexact on purpose: no exact-alarm permission.
class Reminder {
  Reminder._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _firstId = 7100;
  static const days = 30;

  static Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Riyadh'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_hifz')),
    );
    _ready = true;
  }

  /// The times to schedule: [hour]:[minute] on each of the next [days] days, skipping today
  /// if that time has passed.
  static List<DateTime> times(DateTime now, int hour, int minute) {
    var first = DateTime(now.year, now.month, now.day, hour, minute);
    if (!first.isAfter(now)) first = DateTime(now.year, now.month, now.day + 1, hour, minute);
    return [for (var i = 0; i < days; i++) DateTime(first.year, first.month, first.day + i, hour, minute)];
  }

  /// Asks for permission (Android 13+) and schedules; returns false when refused.
  static Future<bool> enable(int hour, int minute, ({String title, String body}) Function(DateTime day) content, String channel) async {
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final ok = await android?.requestNotificationsPermission() ?? true;
    if (!ok) return false;
    await schedule(hour, minute, content, channel);
    return true;
  }

  static Future<void> schedule(int hour, int minute, ({String title, String body}) Function(DateTime day) content, String channel) async {
    await _init();
    await disable();
    final now = tz.TZDateTime.now(tz.local);
    final list = times(DateTime(now.year, now.month, now.day, now.hour, now.minute, now.second), hour, minute);
    for (var i = 0; i < list.length; i++) {
      final t = list[i];
      final c = content(t);
      await _plugin.zonedSchedule(
        id: _firstId + i,
        title: c.title,
        body: c.body,
        scheduledDate: tz.TZDateTime(tz.local, t.year, t.month, t.day, t.hour, t.minute),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'daily_review',
            channel,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            color: const Color(0xFF0F5C63),
            styleInformation: BigTextStyleInformation(c.body),
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  static Future<void> disable() async {
    await _init();
    for (var i = 0; i < days; i++) {
      await _plugin.cancel(id: _firstId + i);
    }
  }
}
