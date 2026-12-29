import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// One notification a day at the hour the page asks for. The page asks again on every start,
/// so the time follows summer time and travel. Inexact on purpose: no exact-alarm permission.
class FlagHour {
  FlagHour._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _id = 2100;
  static bool _ready = false;

  static Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Riyadh'));
    }
    await _plugin.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_flag')));
    _ready = true;
  }

  /// The next [hour]:[minute] after [now].
  static DateTime next(DateTime now, int hour, int minute) {
    final t = DateTime(now.year, now.month, now.day, hour, minute);
    return t.isAfter(now) ? t : DateTime(now.year, now.month, now.day + 1, hour, minute);
  }

  /// Schedules the daily reminder. With [ask], shows the permission question first (Android 13+).
  /// Returns false when notifications are not allowed.
  static Future<bool> on({required int hour, required int minute, required String title, required String body, required bool ask}) async {
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final ok = ask ? await android?.requestNotificationsPermission() ?? true : await android?.areNotificationsEnabled() ?? true;
    if (!ok) return false;
    final now = tz.TZDateTime.now(tz.local);
    final t = next(DateTime(now.year, now.month, now.day, now.hour, now.minute, now.second), hour, minute);
    await _plugin.zonedSchedule(
      id: _id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime(tz.local, t.year, t.month, t.day, t.hour, t.minute),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'flag_hour',
          title,
          importance: Importance.high,
          priority: Priority.high,
          color: const Color(0xFFD8321F),
          styleInformation: BigTextStyleInformation(body),
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
    return true;
  }

  static Future<void> off() async {
    await _init();
    await _plugin.cancel(id: _id);
  }
}
