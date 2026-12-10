import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// The next Gregorian date of a yearly hijri date (Umm al-Qura), from [today] on.
/// A day 30 in a 29-day month falls on the 29th.
DateTime nextHijriDate(int hMonth, int hDay, DateTime today) {
  final d0 = DateTime(today.year, today.month, today.day);
  var y = HijriCalendar.fromDate(d0).hYear;
  for (var i = 0; i < 3; i++, y++) {
    final first = HijriCalendar().hijriToGregorian(y, hMonth, 1);
    final next = hMonth == 12 ? HijriCalendar().hijriToGregorian(y + 1, 1, 1) : HijriCalendar().hijriToGregorian(y, hMonth + 1, 1);
    final len = DateTime(next.year, next.month, next.day).difference(DateTime(first.year, first.month, first.day)).inDays;
    final day = hDay.clamp(1, len);
    final g = DateTime(first.year, first.month, first.day).add(Duration(days: day - 1));
    if (!g.isBefore(d0)) return g;
  }
  return d0;
}

/// One yearly reminder on the user's zakat date, at 10:00. Rescheduled on every start
/// (the hijri year is shorter than the Gregorian one). Inexact on purpose: no exact-alarm permission.
class Reminder {
  Reminder._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _id = 8101;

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
      settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_zakat')),
    );
    _ready = true;
  }

  /// Asks for permission (Android 13+) and schedules; returns false when refused.
  static Future<bool> enable({required int month, required int day, required String title, required String body, required String channel}) async {
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final ok = await android?.requestNotificationsPermission() ?? true;
    if (!ok) return false;
    await schedule(month: month, day: day, title: title, body: body, channel: channel);
    return true;
  }

  /// The next 10:00 on the hijri [month]/[day]; when today is that day and 10:00 has
  /// passed, the next year's date (so re-opening the app never repeats the reminder).
  static DateTime nextFire(int month, int day, DateTime now) {
    var d = nextHijriDate(month, day, now);
    var at = DateTime(d.year, d.month, d.day, 10);
    if (!at.isAfter(now)) {
      d = nextHijriDate(month, day, DateTime(now.year, now.month, now.day).add(const Duration(days: 1)));
      at = DateTime(d.year, d.month, d.day, 10);
    }
    return at;
  }

  static Future<void> schedule({required int month, required int day, required String title, required String body, required String channel}) async {
    await _init();
    await _plugin.cancel(id: _id);
    final now = tz.TZDateTime.now(tz.local);
    final f = nextFire(month, day, DateTime(now.year, now.month, now.day, now.hour, now.minute, now.second));
    final at = tz.TZDateTime(tz.local, f.year, f.month, f.day, f.hour);
    await _plugin.zonedSchedule(
      id: _id,
      title: title,
      body: body,
      scheduledDate: at,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'zakat_date',
          channel,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          color: const Color(0xFF1F6B5C),
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  static Future<void> disable() async {
    await _init();
    await _plugin.cancel(id: _id);
  }
}
