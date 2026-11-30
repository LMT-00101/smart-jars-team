import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_jars/data/services/bank_api_service.dart';
import 'package:smart_jars/data/services/prefs_service.dart';

import '../helpers/mocks.dart';

/// Two items copied from a real `GET https://api.vietqr.io/v2/banks` response.
final realResponse = jsonEncode({
  'code': '00',
  'desc': 'Get Bank list successful! Total 2 banks',
  'data': [
    {
      'id': 43,
      'name': 'Ngân hàng TMCP Ngoại Thương Việt Nam',
      'code': 'VCB',
      'bin': '970436',
      'shortName': 'Vietcombank',
      'logo': 'https://cdn.vietqr.io/img/VCB.png',
      'transferSupported': 1,
      'lookupSupported': 1,
      'short_name': 'Vietcombank',
      'support': 3,
      'isTransfer': 1,
      'swift_code': 'BFTVVNVX',
    },
    {
      'id': 17,
      'name': 'Ngân hàng TMCP Công thương Việt Nam',
      'code': 'ICB',
      'bin': '970415',
      'shortName': 'VietinBank',
      'logo': 'https://cdn.vietqr.io/img/ICB.png',
      'transferSupported': 1,
      'lookupSupported': 1,
      'short_name': 'VietinBank',
      'support': 3,
      'isTransfer': 1,
      'swift_code': 'ICBVVNVX',
    },
  ],
});

String oneBank(String shortName) => jsonEncode({
  'code': '00',
  'data': [
    {'bin': '970400', 'code': 'X', 'shortName': shortName, 'name': shortName},
  ],
});

void main() {
  group('parseVietQrBanks', () {
    test('reads bin, code, shortName, name, logo; sorted by short name', () {
      final banks = parseVietQrBanks(realResponse);
      expect(banks.map((b) => b.shortName), ['Vietcombank', 'VietinBank']);
      expect(banks.first.toMap(), {
        'bin': '970436',
        'code': 'VCB',
        'shortName': 'Vietcombank',
        'name': 'Ngân hàng TMCP Ngoại Thương Việt Nam',
        'logo': 'https://cdn.vietqr.io/img/VCB.png',
      });
    });

    test('rejects an error response or an empty list', () {
      expect(
        () => parseVietQrBanks('{"code":"99","desc":"error","data":[]}'),
        throwsFormatException,
      );
      expect(
        () => parseVietQrBanks('{"code":"00","data":[{"bin":""}]}'),
        throwsFormatException,
      );
    });

    test('the bundled fallback asset is a real, complete list', () {
      final banks = parseVietQrBanks(
        File(BankApiService.fallbackAsset).readAsStringSync(),
      );
      expect(banks.length, greaterThanOrEqualTo(70));
      expect(banks.map((b) => b.bin), contains('970436'));
    });

    test('Bank.matches searches short name, code, full name and BIN', () {
      final vcb = parseVietQrBanks(realResponse).first;
      expect(vcb.matches(''), isTrue);
      expect(vcb.matches('vietcom'), isTrue);
      expect(vcb.matches('vcb'), isTrue);
      expect(vcb.matches('ngoại thương'), isTrue);
      expect(vcb.matches('970436'), isTrue);
      expect(vcb.matches('acb'), isFalse);
    });
  });

  group('BankApiService.banks', () {
    late MockHttpClient client;
    late PrefsService prefs;
    final now = DateTime(2026, 11, 21, 10);

    setUpAll(() => registerFallbackValue(Uri()));

    Future<void> makePrefs([Map<String, Object> values = const {}]) async {
      SharedPreferences.setMockInitialValues(values);
      prefs = PrefsService(await SharedPreferences.getInstance());
    }

    BankApiService service() => BankApiService(
      httpClient: client,
      preferences: prefs,
      loadAsset: () async => oneBank('Asset Bank'),
      now: () => now,
    );

    void networkAnswers(int status, String body) {
      when(
        () => client.get(any()),
      ).thenAnswer((_) async => http.Response.bytes(utf8.encode(body), status));
    }

    setUp(() async {
      client = MockHttpClient();
      await makePrefs();
    });

    test('fresh cache: no network call', () async {
      await prefs.saveBanksCache(
        oneBank('Cached'),
        now.subtract(const Duration(days: 1)),
      );
      final banks = await service().banks();
      expect(banks.single.shortName, 'Cached');
      verifyNever(() => client.get(any()));
    });

    test('no cache: calls VietQR and saves the response', () async {
      networkAnswers(200, realResponse);
      final banks = await service().banks();
      expect(banks, hasLength(2));
      verify(() => client.get(BankApiService.banksUri)).called(1);
      expect(prefs.banksCacheJson, realResponse);
      expect(prefs.banksCachedAt, now);
    });

    test('expired cache is refreshed from the network', () async {
      await prefs.saveBanksCache(
        oneBank('Old'),
        now.subtract(const Duration(days: 8)),
      );
      networkAnswers(200, realResponse);
      final banks = await service().banks();
      expect(banks.first.shortName, 'Vietcombank');
    });

    test('network error: falls back to the stale cache', () async {
      await prefs.saveBanksCache(
        oneBank('Old'),
        now.subtract(const Duration(days: 30)),
      );
      when(() => client.get(any())).thenThrow(const SocketException('offline'));
      final banks = await service().banks();
      expect(banks.single.shortName, 'Old');
    });

    test('network error and no cache: uses the bundled asset', () async {
      networkAnswers(503, 'Service Unavailable');
      final banks = await service().banks();
      expect(banks.single.shortName, 'Asset Bank');
      expect(prefs.banksCacheJson, isNull);
    });

    test('unexpected body from VietQR: uses the asset', () async {
      networkAnswers(200, '{"code":"11","desc":"error"}');
      final banks = await service().banks();
      expect(banks.single.shortName, 'Asset Bank');
    });
  });
}
