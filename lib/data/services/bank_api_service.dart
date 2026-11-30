import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../models/bank.dart';
import 'prefs_service.dart';

/// Parses a VietQR `GET /v2/banks` response: `{code: "00", desc, data: [...]}`.
/// Items without `bin` or `shortName` are dropped; sorted by short name.
/// Throws [FormatException] when the body is not a successful bank list.
List<Bank> parseVietQrBanks(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! Map<String, dynamic> || decoded['code'] != '00') {
    throw const FormatException('Not a successful VietQR bank list');
  }
  final data = decoded['data'];
  if (data is! List) throw const FormatException('Missing data');
  final banks = [
    for (final item in data)
      if (item is Map<String, dynamic>) Bank.fromMap(item),
  ].where((b) => b.bin.isNotEmpty && b.shortName.isNotEmpty).toList();
  if (banks.isEmpty) throw const FormatException('Empty bank list');
  banks.sort(
    (a, b) => a.shortName.toLowerCase().compareTo(b.shortName.toLowerCase()),
  );
  return banks;
}

/// Vietnamese bank list from the public VietQR API, called directly by the
/// app (not through our backend).
///
/// Order: fresh cache (< [cacheTtl]) → network (saved to cache) → stale cache →
/// the bundled `assets/banks_fallback.json` (a real response saved in Phase 3).
class BankApiService {
  BankApiService({
    required http.Client httpClient,
    required PrefsService preferences,
    Future<String> Function()? loadAsset,
    DateTime Function()? now,
  }) : _http = httpClient,
       _prefs = preferences,
       _loadAsset = loadAsset ?? _bundledAsset,
       _now = now ?? DateTime.now;

  static final Uri banksUri = Uri.parse('https://api.vietqr.io/v2/banks');
  static const String fallbackAsset = 'assets/banks_fallback.json';
  static const Duration cacheTtl = Duration(days: 7);
  static const Duration timeout = Duration(seconds: 15);

  final http.Client _http;
  final PrefsService _prefs;
  final Future<String> Function() _loadAsset;
  final DateTime Function() _now;

  static Future<String> _bundledAsset() => rootBundle.loadString(fallbackAsset);

  Future<List<Bank>> banks() async {
    final cached = _prefs.banksCacheJson;
    final cachedAt = _prefs.banksCachedAt;
    if (cached != null &&
        cachedAt != null &&
        _now().difference(cachedAt) < cacheTtl) {
      final fromCache = _tryParse(cached);
      if (fromCache != null) return fromCache;
    }

    try {
      final response = await _http.get(banksUri).timeout(timeout);
      if (response.statusCode == 200) {
        final body = utf8.decode(response.bodyBytes);
        final banks = parseVietQrBanks(body);
        await _prefs.saveBanksCache(body, _now());
        return banks;
      }
    } on Exception {
      // Offline, timeout or unexpected body: fall back below.
    }

    if (cached != null) {
      final stale = _tryParse(cached);
      if (stale != null) return stale;
    }
    return parseVietQrBanks(await _loadAsset());
  }

  static List<Bank>? _tryParse(String body) {
    try {
      return parseVietQrBanks(body);
    } on FormatException {
      return null;
    }
  }
}
