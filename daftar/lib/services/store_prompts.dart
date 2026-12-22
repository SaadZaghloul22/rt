import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Google Play in-app review, a one-time "rate us" card, and in-app update.
/// - The review sheet is requested after a success moment, from the 2nd launch, at least
///   one day after first use, and at most once every 45 days (Play applies its own quota too).
/// - The card appears after two successes until it is used or dismissed. It sends everyone
///   to the store page: no "do you like the app?" gate and no reward, as Play policy requires.
/// - The "what is missing?" card appears from the 3rd launch, at least two days after first use, once.
///   It only opens the owner's own email app; nothing is collected.
/// - The update check runs at most every 12 hours as a flexible update.
class StorePrompts {
  StorePrompts._();

  static SharedPreferences? _prefs;
  static const _launches = 'sp_launches';
  static const _first = 'sp_first';
  static const _reviewAt = 'sp_review_at';
  static const _updateAt = 'sp_update_at';
  static const _wins = 'sp_wins';
  static const _cardDone = 'sp_card_done';
  static const _askDone = 'sp_ask_done';

  /// Shows or hides the rate card.
  static final card = ValueNotifier<bool>(false);

  /// Shows or hides the "what is missing?" card.
  static final ask = ValueNotifier<bool>(false);

  static Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    await prefs.setInt(_launches, (prefs.getInt(_launches) ?? 0) + 1);
    if (prefs.getString(_first) == null) await prefs.setString(_first, DateTime.now().toIso8601String());
    card.value = cardAllowed(wins: prefs.getInt(_wins) ?? 0, done: prefs.getBool(_cardDone) ?? false);
    ask.value = askAllowed(
      launches: prefs.getInt(_launches) ?? 0,
      first: DateTime.tryParse(prefs.getString(_first) ?? ''),
      done: prefs.getBool(_askDone) ?? false,
    );
  }

  static bool askAllowed({required int launches, DateTime? first, required bool done, DateTime? now}) =>
      !done && launches >= 3 && first != null && (now ?? DateTime.now()).difference(first).inHours >= 48;

  /// The question was answered or closed: never show it again.
  static Future<void> closeAsk() async {
    ask.value = false;
    await _prefs?.setBool(_askDone, true);
  }

  static bool cardAllowed({required int wins, required bool done}) => !done && wins >= 2;

  static bool reviewAllowed({required int launches, DateTime? first, DateTime? last, DateTime? now}) {
    final t = now ?? DateTime.now();
    if (launches < 2 || first == null || t.difference(first).inHours < 24) return false;
    return last == null || t.difference(last).inDays >= 45;
  }

  /// Call right after something went well (a result, a share, a saved item).
  static Future<void> success() async {
    final p = _prefs;
    if (p == null) return;
    final wins = (p.getInt(_wins) ?? 0) + 1;
    await p.setInt(_wins, wins);
    card.value = cardAllowed(wins: wins, done: p.getBool(_cardDone) ?? false);
    final ok = reviewAllowed(
      launches: p.getInt(_launches) ?? 0,
      first: DateTime.tryParse(p.getString(_first) ?? ''),
      last: DateTime.tryParse(p.getString(_reviewAt) ?? ''),
    );
    if (!ok) return;
    try {
      final review = InAppReview.instance;
      if (await review.isAvailable()) {
        await p.setString(_reviewAt, DateTime.now().toIso8601String());
        await review.requestReview();
      }
    } catch (e) {
      debugPrint('review: $e');
    }
  }

  /// The card was used or closed: never show it again.
  static Future<void> closeCard() async {
    card.value = false;
    await _prefs?.setBool(_cardDone, true);
  }

  /// Opens this app's Play store page; returns false when it could not.
  static Future<bool> openStore() async {
    try {
      await InAppReview.instance.openStoreListing();
      return true;
    } catch (e) {
      debugPrint('store: $e');
      return false;
    }
  }

  static Future<void> checkUpdate(
    GlobalKey<ScaffoldMessengerState> messenger, {
    required String readyText,
    required String restartText,
  }) async {
    final p = _prefs;
    if (p == null) return;
    final last = DateTime.tryParse(p.getString(_updateAt) ?? '');
    if (last != null && DateTime.now().difference(last) < const Duration(hours: 12)) return;
    await p.setString(_updateAt, DateTime.now().toIso8601String());
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable || !info.flexibleUpdateAllowed) return;
      final r = await InAppUpdate.startFlexibleUpdate();
      if (r != AppUpdateResult.success) return;
      messenger.currentState?.showSnackBar(SnackBar(
        content: Text(readyText),
        duration: const Duration(seconds: 12),
        action: SnackBarAction(label: restartText, onPressed: () => InAppUpdate.completeFlexibleUpdate()),
      ));
    } catch (e) {
      debugPrint('update: $e');
    }
  }
}
