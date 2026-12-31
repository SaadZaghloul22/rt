import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app speaks Egyptian to Egyptian phones and plain Arabic, with the Gulf's own car words, to everyone else.
/// The owner of the phone can switch either way in the settings.
class Dialect {
  Dialect._();

  static final egyptian = ValueNotifier<bool>(true);
  static SharedPreferences? _prefs;

  static void init(SharedPreferences prefs, {String? country}) {
    _prefs = prefs;
    egyptian.value = prefs.getBool('egyptian') ?? country?.toUpperCase() == 'EG';
  }

  static void set(bool eg) {
    egyptian.value = eg;
    _prefs?.setBool('egyptian', eg);
  }
}

/// [eg] in Egyptian or [ar] in plain Arabic.
String say(String eg, String ar) => Dialect.egyptian.value ? eg : ar;
