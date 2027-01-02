import 'dart:typed_data';

import 'package:flutter/services.dart';

enum MicAnswer { yes, no, never }

/// The phone's microphone and speech engine. Tests use their own.
abstract class Ear {
  /// [renew]: a good moment to try another setting of the engine, which takes it a second or more.
  Future<void> open({bool renew = false});
  Future<List<int>> hear(Float32List pcm);
  Future<void> close();
  Stream<Float32List> sound();
  Future<bool> allowed();
  Future<MicAnswer> ask();
  Future<void> openSettings();
  Future<void> awake(bool on);

  /// A short shake of the phone, with a soft sound or without.
  Future<void> alert({required bool sound});
}

class PhoneEar implements Ear {
  static const _ear = MethodChannel('hifz/ear');
  static const _mic = EventChannel('hifz/mic');

  /// Milliseconds of work per second of sound, for the tests' report.
  double speed = 0;
  int threads = 0;

  @override
  Future<void> open({bool renew = false}) async => threads = await _ear.invokeMethod<int>('open', renew) ?? 0;

  @override
  Future<List<int>> hear(Float32List pcm) async {
    final r = (await _ear.invokeMapMethod<String, Object?>('hear', pcm))!;
    speed = (r['ms']! as int) / (pcm.length / 16000);
    return r['ids']! as List<int>;
  }

  @override
  Future<void> close() => _ear.invokeMethod('close');

  @override
  Stream<Float32List> sound() => _mic.receiveBroadcastStream().map((e) => e as Float32List);

  @override
  Future<bool> allowed() async => await _ear.invokeMethod<bool>('allowed') ?? false;

  @override
  Future<MicAnswer> ask() async => switch (await _ear.invokeMethod<String>('ask')) {
        'yes' => MicAnswer.yes,
        'never' => MicAnswer.never,
        _ => MicAnswer.no,
      };

  @override
  Future<void> openSettings() => _ear.invokeMethod('settings');

  @override
  Future<void> awake(bool on) => _ear.invokeMethod('awake', on);

  @override
  Future<void> alert({required bool sound}) => _ear.invokeMethod('alert', sound);
}
