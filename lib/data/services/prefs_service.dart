import 'package:shared_preferences/shared_preferences.dart';

/// Typed access to local preferences (skin, text size...).
class PrefsService {
  PrefsService(this._prefs);

  final SharedPreferences _prefs;

  static const _skinKey = 'appearance.skin';
  static const _textScaleKey = 'appearance.textScale';

  String? get skin => _prefs.getString(_skinKey);
  Future<void> setSkin(String value) => _prefs.setString(_skinKey, value);

  double? get textScale => _prefs.getDouble(_textScaleKey);
  Future<void> setTextScale(double value) =>
      _prefs.setDouble(_textScaleKey, value);

  static const _balanceHiddenKey = 'home.balanceHidden';

  /// Whether the wallet balance on Home is masked (eye icon).
  bool get balanceHidden => _prefs.getBool(_balanceHiddenKey) ?? false;
  Future<void> setBalanceHidden(bool value) =>
      _prefs.setBool(_balanceHiddenKey, value);

  static const _banksCacheKey = 'banks.cacheJson';
  static const _banksCachedAtKey = 'banks.cachedAtMs';

  /// Last VietQR bank list response (raw JSON) and when it was saved.
  String? get banksCacheJson => _prefs.getString(_banksCacheKey);
  DateTime? get banksCachedAt {
    final ms = _prefs.getInt(_banksCachedAtKey);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> saveBanksCache(String json, DateTime at) async {
    await _prefs.setString(_banksCacheKey, json);
    await _prefs.setInt(_banksCachedAtKey, at.millisecondsSinceEpoch);
  }

  static const _recentSearchesKey = 'search.recent';
  static const maxRecentSearches = 10;

  /// Last search keywords, newest first (at most [maxRecentSearches]).
  List<String> get recentSearches =>
      _prefs.getStringList(_recentSearchesKey) ?? const [];

  /// Puts [keyword] (trimmed) first, removing an earlier copy (ignoring case).
  Future<void> addRecentSearch(String keyword) async {
    final value = keyword.trim();
    if (value.isEmpty) return;
    final lower = value.toLowerCase();
    final next = [
      value,
      ...recentSearches.where((k) => k.toLowerCase() != lower),
    ].take(maxRecentSearches).toList();
    await _prefs.setStringList(_recentSearchesKey, next);
  }

  Future<void> clearRecentSearches() => _prefs.remove(_recentSearchesKey);

  static const _systemNotificationsKey = 'notifications.systemEnabled';

  /// "Cài đặt thông báo": show system notifications for new ones (default on).
  bool get systemNotificationsEnabled =>
      _prefs.getBool(_systemNotificationsKey) ?? true;
  Future<void> setSystemNotificationsEnabled(bool value) =>
      _prefs.setBool(_systemNotificationsKey, value);
}
