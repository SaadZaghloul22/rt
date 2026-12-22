import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Speaks through the voices installed on the phone.
abstract class Voice {
  /// False when the phone has no voice for the language.
  Future<bool> say(String text, String lang, {bool slow = false});
  Future<void> stop();
}

class PhoneVoice implements Voice {
  final _tts = FlutterTts();
  final _codes = <String, String?>{};

  static const _tries = {
    'ar': ['ar-SA', 'ar-XA', 'ar-EG', 'ar'],
    'bn': ['bn-BD', 'bn-IN', 'bn'],
    'hi': ['hi-IN', 'hi'],
    'ur': ['ur-PK', 'ur-IN', 'ur'],
    'id': ['id-ID', 'in-ID', 'id'],
    'fil': ['fil-PH', 'tl-PH', 'fil'],
    'en': ['en-GB', 'en-US', 'en'],
  };

  Future<String?> _code(String lang) async {
    if (_codes[lang] != null) return _codes[lang];
    for (final c in _tries[lang]!) {
      if (await _tts.isLanguageAvailable(c) == true) return _codes[lang] = c;
    }
    return null;
  }

  @override
  Future<bool> say(String text, String lang, {bool slow = false}) async {
    try {
      final code = await _code(lang);
      if (code == null) return false;
      await _tts.stop();
      await _tts.setLanguage(code);
      await _tts.setSpeechRate(slow ? .28 : .45);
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
    } catch (_) {
      // Nothing was speaking.
    }
  }
}

/// For tests: remembers what it was asked to say.
class SilentVoice implements Voice {
  final said = <(String, String)>[];
  bool works = true;

  @override
  Future<bool> say(String text, String lang, {bool slow = false}) async {
    said.add((lang, text));
    return works;
  }

  @override
  Future<void> stop() async {}
}
