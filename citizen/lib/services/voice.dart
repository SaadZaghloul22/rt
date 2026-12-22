import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Reads German and English aloud with the voices installed on the phone.
abstract class Voice {
  /// False when the phone has no voice for the language.
  Future<bool> say(String text, {required bool german, bool slow = false});
  Future<void> stop();
}

class PhoneVoice implements Voice {
  final _tts = FlutterTts();
  final _codes = <bool, String?>{};

  Future<String?> _code(bool german) async {
    if (_codes[german] != null) return _codes[german];
    for (final c in german ? const ['de-DE', 'de-AT', 'de'] : const ['en-US', 'en-GB', 'en']) {
      if (await _tts.isLanguageAvailable(c) == true) return _codes[german] = c;
    }
    return null;
  }

  @override
  Future<bool> say(String text, {required bool german, bool slow = false}) async {
    try {
      final code = await _code(german);
      if (code == null) return false;
      await _tts.stop();
      await _tts.setLanguage(code);
      await _tts.setSpeechRate(slow ? .3 : .45);
      await _tts.speak(text);
      return true;
    } catch (e) {
      debugPrint('voice: $e');
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (e) {
      debugPrint('voice: $e');
    }
  }
}

/// For tests: remembers what it was asked to say.
class SilentVoice implements Voice {
  final said = <String>[];
  final bool works;
  SilentVoice({this.works = true});

  @override
  Future<bool> say(String text, {required bool german, bool slow = false}) async {
    said.add(text);
    return works;
  }

  @override
  Future<void> stop() async {}
}
