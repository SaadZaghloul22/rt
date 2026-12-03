import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'tariffs.dart';

/// Tariffs ship with the app and are refreshed from a published file, so a price
/// change reaches users without a new release. The newest valid copy wins.
class TariffStore extends ChangeNotifier {
  static const remoteUrl = 'https://raw.githubusercontent.com/SaadZaghloul22/azkar/main/docs/tariffs/electricity.json';
  static const _cacheKey = 'tariffs_json';
  static const _checkedKey = 'tariffs_checked';
  static const checkEvery = Duration(hours: 12);

  final SharedPreferences? prefs;
  final Future<String?> Function()? fetcher;
  TariffStore(this.prefs, {this.fetcher});

  /// For tests and screenshots.
  TariffStore.ready(TariffBook b)
      : prefs = null,
        fetcher = null {
    book = b;
  }

  TariffBook? book;
  bool loading = false;
  bool refreshing = false;
  bool failed = false;
  DateTime? checkedAt;

  bool get ready => book != null;

  static bool newer(TariffBook a, TariffBook b) =>
      a.version != b.version ? a.version > b.version : a.updated.isAfter(b.updated);

  void _take(TariffBook b) {
    if (book == null || newer(b, book!)) book = b;
  }

  Future<void> load(AssetBundle bundle) async {
    if (book != null || loading) return;
    loading = true;
    notifyListeners();
    try {
      _take(TariffBook.parse(await bundle.loadString('assets/data/tariffs.json')));
    } catch (e) {
      debugPrint('tariffs asset: $e');
    }
    final cached = prefs?.getString(_cacheKey);
    if (cached != null) {
      try {
        _take(TariffBook.parse(cached));
      } catch (_) {
        prefs?.remove(_cacheKey);
      }
    }
    final t = prefs?.getInt(_checkedKey);
    if (t != null) checkedAt = DateTime.fromMillisecondsSinceEpoch(t);
    loading = false;
    failed = book == null;
    notifyListeners();
    if (checkedAt == null || DateTime.now().difference(checkedAt!) > checkEvery) {
      refresh();
    }
  }

  Future<String?> _get() async {
    if (fetcher != null) return fetcher!();
    final r = await http.get(Uri.parse(remoteUrl)).timeout(const Duration(seconds: 12));
    return r.statusCode == 200 ? r.body : null;
  }

  /// Returns true when the file was reached (whether or not it was newer).
  Future<bool> refresh() async {
    if (refreshing) return false;
    refreshing = true;
    notifyListeners();
    var ok = false;
    try {
      final text = await _get();
      if (text != null) {
        final b = TariffBook.parse(text);
        ok = true;
        checkedAt = DateTime.now();
        prefs?.setInt(_checkedKey, checkedAt!.millisecondsSinceEpoch);
        if (book == null || !newer(book!, b)) {
          book = b;
          prefs?.setString(_cacheKey, text);
        }
        failed = false;
      }
    } catch (e) {
      debugPrint('tariffs refresh: $e');
    }
    refreshing = false;
    notifyListeners();
    return ok;
  }
}
