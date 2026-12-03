import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../core/format.dart';
import '../l10n/strings.dart';
import '../state/alerts.dart';
import '../state/app_state.dart';
import 'widget_sync.dart';

const fxTask = 'fx.refresh';

/// Set by FxWidgetProvider.kt while a widget is on the home screen.
const widgetOnKey = 'widget_on';

String savedLang(SharedPreferences prefs) =>
    prefs.getString('lang') ?? (PlatformDispatcher.instance.locale.languageCode == 'ar' ? 'ar' : 'en');

class Notifier {
  Notifier._();
  static final instance = Notifier._();
  final plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    await plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_fx')),
    );
    _ready = true;
  }

  Future<bool> requestPermission() async {
    await init();
    final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? true;
  }

  Future<void> showFired(RateAlert a, String lang) async {
    await init();
    final details = AndroidNotificationDetails(
      'rate_alerts',
      tx(lang, 'ch_alerts'),
      channelDescription: tx(lang, 'ch_alerts_desc'),
      importance: Importance.high,
      priority: Priority.high,
      color: const Color(0xFF0E5A43),
    );
    await plugin.show(
      id: 2000 + a.id,
      title: tx(lang, a.above ? 'n_up' : 'n_down', {'a': a.from, 'b': a.to}),
      body: tx(lang, 'n_body', {
        'a': a.from,
        'b': a.to,
        't': fmtRate(a.target),
        'r': a.firedRate == null ? '—' : fmtRate(a.firedRate!),
      }),
      notificationDetails: NotificationDetails(android: details),
    );
  }
}

/// Background run: rates are daily, so every few hours is plenty.
@pragma('vm:entry-point')
void fxDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final lang = savedLang(prefs);
      await initializeDateFormatting(lang);
      final store = AlertStore(prefs);
      final alerts = store.load();
      final widget = prefs.getBool(widgetOnKey) ?? false;
      if (!alerts.any((a) => a.enabled) && !widget) return true;
      final rates = await RatesService(prefs).fetch();
      if (widget) await WidgetSync.pushFromPrefs(prefs, rates, lang);
      final r = evaluateAlerts(alerts, rates.values);
      if (r.fired.isNotEmpty) {
        await store.save(r.updated);
        for (final a in r.fired) {
          await Notifier.instance.showFired(a, lang);
        }
      }
      return true;
    } catch (e) {
      debugPrint('fx worker: $e');
      return true;
    }
  });
}

/// Keeps the periodic job registered only while alerts or a widget need it.
Future<void> syncWork(bool anyAlertEnabled) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final need = anyAlertEnabled || (prefs.getBool(widgetOnKey) ?? false);
    await Workmanager().initialize(fxDispatcher);
    if (need) {
      await Workmanager().registerPeriodicTask(
        fxTask,
        fxTask,
        frequency: const Duration(hours: 3),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } else {
      await Workmanager().cancelByUniqueName(fxTask);
    }
  } catch (e) {
    debugPrint('syncWork: $e');
  }
}
