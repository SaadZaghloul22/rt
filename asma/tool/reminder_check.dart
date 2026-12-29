// Not part of the app: a tiny start file that calls the app's own notification code in a release build.
// tool/reminder_check.sh builds it, runs it on an emulator and asks Android whether the notification is really there.
import 'package:flutter/widgets.dart';
import 'package:asma/services/reminder.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox());
  try {
    final ok = await Reminder.enable(9, 0, (_) => (title: 'check', body: 'check'), 'check');
    debugPrint('CHECK set=$ok');
  } catch (e) {
    debugPrint('CHECK error $e');
  }
}
