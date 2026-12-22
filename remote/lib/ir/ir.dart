import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'codes.dart';

/// The phone's infrared transmitter.
class Ir {
  Ir._();

  static const _channel = MethodChannel('ir');

  /// False on phones without a transmitter: the app then explains why it cannot control anything.
  static final available = ValueNotifier<bool>(true);

  /// Goes up with every signal that left the phone; the remotes blink their light on it.
  static final sent = ValueNotifier<int>(0);

  static Future<void> check() async {
    try {
      available.value = await _channel.invokeMethod<bool>('has') ?? false;
    } catch (e) {
      debugPrint('ir: $e');
      available.value = false;
    }
  }

  static Future<bool> send(Signal s) async {
    sent.value++;
    try {
      return await _channel.invokeMethod<bool>('send', {'freq': s.freq, 'pattern': s.pattern}) ?? false;
    } catch (e) {
      debugPrint('ir: $e');
      return false;
    }
  }
}
