import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// One daily practice reminder at the time the user picks. Inexact on purpose:
/// a few minutes late is fine and needs no exact-alarm permission.
class Reminder {
  Reminder._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _id = 7001;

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
      settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_qudrat')),
    );
    _ready = true;
  }

  /// Asks for permission (Android 13+) and schedules; returns false when refused.
  static Future<bool> enable({required int hour, required int minute, required String title, required String body}) async {
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final ok = await android?.requestNotificationsPermission() ?? true;
    if (!ok) return false;
    await schedule(hour: hour, minute: minute, title: title, body: body);
    return true;
  }

  static Future<void> schedule({required int hour, required int minute, required String title, required String body}) async {
    await _init();
    await _plugin.cancel(id: _id);
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    await _plugin.zonedSchedule(
      id: _id,
      title: title,
      body: body,
      scheduledDate: at,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_practice',
          'تذكير التدريب اليومي',
          channelDescription: 'تذكير يومي بالتدريب على أسئلة القدرات',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          color: Color(0xFF3B2A78),
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> disable() async {
    await _init();
    await _plugin.cancel(id: _id);
  }
}
