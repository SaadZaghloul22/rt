// Not part of the app: a tiny start file that calls the app's own notification code in a release build.
// tool/reminder_check.sh builds it, runs it on an emulator and asks Android whether the notification is really there.
import 'package:flutter/widgets.dart';
import 'package:fx_convert/services/background.dart';
import 'package:fx_convert/state/alerts.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox());
  try {
    final ok = await Notifier.instance.showFired(const RateAlert(id: 1, from: 'USD', to: 'EGP', above: true, target: 50), 'en').then((_) => true);
    debugPrint('CHECK set=$ok');
  } catch (e) {
    debugPrint('CHECK error $e');
  }
}
