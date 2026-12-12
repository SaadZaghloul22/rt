import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../l10n/strings.dart';
import 'jobs_service.dart';
import 'world_jobs.dart';

const jobsTask = 'jobs.daily';
const alertOnKey = 'ja_on';
const alertQueryKey = 'ja_q';

/// Country code of the alert, or REMOTE_FEEDS for the remote feeds.
const alertCountryKey = 'ja_c';
const seenKey = 'ja_seen';

/// New job ids since the last check. The first check only records what exists,
/// so the user is not told about jobs that were already there.
({List<String> fresh, List<String> seen}) newJobs(List<String> current, List<String> seen) {
  if (seen.isEmpty) return (fresh: const [], seen: current.take(400).toList());
  final known = seen.toSet();
  final fresh = current.where((id) => !known.contains(id)).toList();
  return (fresh: fresh, seen: [...fresh, ...seen].take(400).toList());
}

String _text(String lang, String key, Map<String, String> args) {
  var s = texts[lang]?[key] ?? texts['en']![key] ?? key;
  args.forEach((k, v) => s = s.replaceAll('{$k}', v));
  return s;
}

class JobNotifier {
  JobNotifier._();
  static final instance = JobNotifier._();
  final plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    await plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_jobs')),
    );
    _ready = true;
  }

  Future<bool> requestPermission() async {
    await init();
    final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? true;
  }

  Future<void> showNew(int count, String query, String lang) async {
    await init();
    final details = AndroidNotificationDetails(
      'new_jobs',
      _text(lang, 'ch_jobs', const {}),
      channelDescription: _text(lang, 'ch_jobs_desc', const {}),
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      color: const Color(0xFF2E2391),
    );
    await plugin.show(
      id: 3000,
      title: _text(lang, 'n_jobs_title', {'n': '$count'}),
      body: _text(lang, 'n_jobs_body', {'q': query}),
      notificationDetails: NotificationDetails(android: details),
    );
  }
}

/// Daily background check for new jobs matching the saved search.
@pragma('vm:entry-point')
void jobsDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      if (!(prefs.getBool(alertOnKey) ?? false)) return true;
      final q = prefs.getString(alertQueryKey) ?? '';
      final cc = prefs.getString(alertCountryKey) ?? 'REMOTE_FEEDS';
      final lang = prefs.getString('lang') ?? 'ar';
      final jobs = cc == 'REMOTE_FEEDS'
          ? await JobsService().search(q)
          : WorldJobsService.search(
              await WorldJobsService(cacheDir: getApplicationSupportDirectory).country(cc, force: true),
              query: q,
            ).jobs;
      final r = newJobs(jobs.map((j) => j.id).toList(), prefs.getStringList(seenKey) ?? const []);
      await prefs.setStringList(seenKey, r.seen);
      if (r.fresh.isNotEmpty) await JobNotifier.instance.showNew(r.fresh.length, q.isEmpty ? '—' : q, lang);
      return true;
    } catch (e) {
      debugPrint('jobs worker: $e');
      return true;
    }
  });
}

/// Turns the daily check on (for [query]) or off.
Future<void> setJobAlert(SharedPreferences prefs, {required bool on, String query = '', String country = 'REMOTE_FEEDS'}) async {
  await prefs.setBool(alertOnKey, on);
  if (on) {
    if (prefs.getString(alertQueryKey) != query || (prefs.getString(alertCountryKey) ?? 'REMOTE_FEEDS') != country) {
      await prefs.remove(seenKey);
    }
    await prefs.setString(alertQueryKey, query);
    await prefs.setString(alertCountryKey, country);
  }
  try {
    await Workmanager().initialize(jobsDispatcher);
    if (on) {
      await Workmanager().registerPeriodicTask(
        jobsTask,
        jobsTask,
        frequency: const Duration(hours: 24),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.replace,
      );
    } else {
      await Workmanager().cancelByUniqueName(jobsTask);
    }
  } catch (e) {
    debugPrint('setJobAlert: $e');
  }
}
