import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_jars/core/app_info.dart';
import 'package:smart_jars/core/carriers.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/core/strings.dart';
import 'package:smart_jars/data/models/money_transaction.dart';
import 'package:smart_jars/data/models/transfer_endpoint.dart';
import 'package:smart_jars/data/repositories/auth_repository.dart';
import 'package:smart_jars/data/repositories/phone_topup_repository.dart';
import 'package:smart_jars/data/repositories/transaction_repository.dart';
import 'package:smart_jars/data/services/image_compress.dart';
import 'package:smart_jars/data/services/prefs_service.dart';

import '../helpers/mocks.dart';

void main() {
  group('carriers', () {
    test('every prefix of the backend table', () {
      const expected = {
        'Viettel': [
          '086',
          '096',
          '097',
          '098',
          '032',
          '033',
          '034',
          '035',
          '036',
          '037',
          '038',
          '039',
        ],
        'Vinaphone': ['088', '091', '094', '081', '082', '083', '084', '085'],
        'MobiFone': ['089', '090', '093', '070', '076', '077', '078', '079'],
        'Vietnamobile': ['092', '052', '056', '058'],
        'Gmobile': ['099', '059'],
      };
      for (final entry in expected.entries) {
        for (final prefix in entry.value) {
          expect(carrierOf('${prefix}1234567'), entry.key, reason: prefix);
        }
      }
    });

    test('052 is Vietnamobile; unknown or too short → null', () {
      expect(carrierOf('0521234567'), 'Vietnamobile');
      expect(carrierOf('0201234567'), isNull);
      expect(carrierOf('05'), isNull);
      expect(carrierOf(''), isNull);
    });

    test('amounts', () {
      expect(topupAmounts, [10000, 20000, 50000, 100000, 200000, 500000]);
    });
  });

  test('appVersion matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version:\s*([^\s+]+)',
      multiLine: true,
    ).firstMatch(pubspec)![1];
    expect(appVersion, version);
  });

  group('canRequestRefund', () {
    final created = DateTime.utc(2026, 11, 1, 3);
    MoneyTransaction tx(String type, {String status = 'success'}) =>
        MoneyTransaction(
          id: 'tx',
          code: 'SJ261101AAAAAA',
          type: type,
          title: 't',
          amount: 1000,
          direction: 'out',
          status: status,
          createdAt: created,
          source: const TxParty(kind: 'wallet', label: 'Ví'),
          target: const TxParty(kind: 'merchant', label: 'x'),
        );

    test('only successful outgoing payments to someone else', () {
      final now = created.add(const Duration(days: 1));
      for (final type in ['expense', 'p2pOut', 'bankTransfer', 'phoneTopup']) {
        expect(tx(type).canRequestRefund(now), isTrue, reason: type);
      }
      for (final type in ['topup', 'withdraw', 'jarTransfer', 'p2pIn']) {
        expect(tx(type).canRequestRefund(now), isFalse, reason: type);
      }
      expect(tx('expense', status: 'failed').canRequestRefund(now), isFalse);
      expect(
        tx('expense', status: 'refundRequested').canRequestRefund(now),
        isFalse,
      );
    });

    test('within 30 days (inclusive)', () {
      final t = tx('expense');
      expect(t.canRequestRefund(created.add(const Duration(days: 30))), isTrue);
      expect(
        t.canRequestRefund(
          created.add(const Duration(days: 30, milliseconds: 1)),
        ),
        isFalse,
      );
      // Phone clock slightly behind the server.
      expect(
        t.canRequestRefund(created.subtract(const Duration(minutes: 1))),
        isTrue,
      );
    });

    test('refund fields are parsed and round-trip', () {
      final map = {
        ...tx('expense', status: 'refundRequested').toMap(),
        'refundRequestedAt': '2026-11-02T03:00:00.000Z',
        'refundReason': 'Hàng lỗi',
      };
      final parsed = MoneyTransaction.fromMap(map);
      expect(parsed.isRefundRequested, isTrue);
      expect(parsed.refundRequestedAt, DateTime.utc(2026, 11, 2, 3));
      expect(parsed.refundReason, 'Hàng lỗi');
      expect(MoneyTransaction.fromMap(parsed.toMap()), parsed);
    });
  });

  test('Firebase requires-recent-login is mapped', () {
    expect(
      mapFirebaseAuthCode('requires-recent-login'),
      'requires_recent_login',
    );
    expect(
      S.errorMessage(const AppException('requires_recent_login')),
      contains('đăng nhập lại'),
    );
  });

  test('new error codes and failure reason are translated', () {
    const generic = 'Đã có lỗi xảy ra. Vui lòng thử lại.';
    for (final code in [
      'not_refundable',
      'refund_window_expired',
      'refund_already_requested',
      'unsupported_carrier',
    ]) {
      expect(S.errorMessage(AppException(code)), isNot(generic), reason: code);
    }
    expect(S.failureReason('carrier_rejected'), 'Nhà mạng từ chối giao dịch');
    expect(S.aboutLimits.join(' '), contains('0000'));
  });

  test('compressAvatar: square 256 px JPEG from a portrait photo', () {
    final photo = img.Image(width: 900, height: 1600);
    final out = compressAvatar(img.encodeJpg(photo))!;
    final decoded = img.decodeJpg(out)!;
    expect(decoded.width, avatarSide);
    expect(decoded.height, avatarSide);
    expect(out.length, lessThan(100 * 1024));
    expect(
      compressAvatar(img.encodePng(img.Image(width: 100, height: 60)))!.length,
      greaterThan(0),
    );
  });

  test('systemNotificationsEnabled: default on, saved', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = PrefsService(await SharedPreferences.getInstance());
    expect(prefs.systemNotificationsEnabled, isTrue);
    await prefs.setSystemNotificationsEnabled(false);
    expect(prefs.systemNotificationsEnabled, isFalse);
  });

  group('repositories', () {
    late MockApiClient api;
    setUp(() => api = MockApiClient());

    final txJson = {
      'id': 'tx-1',
      'code': 'SJ261122ABCDEF',
      'type': 'phoneTopup',
      'title': 'Nạp tiền điện thoại Viettel',
      'amount': 50000,
      'direction': 'out',
      'status': 'success',
      'createdAt': '2026-11-22T03:00:00.000Z',
      'source': {'kind': 'wallet', 'id': null, 'label': 'Ví'},
      'target': {
        'kind': 'phone',
        'id': '0987654321',
        'label': 'Viettel 0987654321',
      },
      'category': 'bills',
      'note': null,
      'receiptId': null,
      'failureReason': null,
      'order': null,
      'refundRequestedAt': null,
      'refundReason': null,
    };

    test('requestRefund sends the trimmed reason, or nothing', () async {
      when(() => api.post(any(), body: any(named: 'body')))
          .thenAnswer((_) async => {...txJson, 'status': 'refundRequested'});
      final repo = ApiTransactionRepository(api);

      final tx = await repo.requestRefund('tx/1', reason: '  Hàng lỗi ');
      expect(tx.isRefundRequested, isTrue);
      await repo.requestRefund('tx-1', reason: '   ');
      verify(
        () => api.post(
          '/transactions/tx%2F1/refund-request',
          body: {'reason': 'Hàng lỗi'},
        ),
      ).called(1);
      verify(() => api.post('/transactions/tx-1/refund-request', body: {}))
          .called(1);
    });

    test('phone top-up body', () async {
      when(() => api.post('/phone-topups', body: any(named: 'body')))
          .thenAnswer((_) async => txJson);
      final tx = await ApiPhoneTopupRepository(api).topup(
        phone: '0987654321',
        amount: 50000,
        from: const JarEndpoint('jar-2'),
      );
      expect(tx.type, 'phoneTopup');
      verify(
        () => api.post(
          '/phone-topups',
          body: {
            'phone': '0987654321',
            'amount': 50000,
            'from': {'kind': 'jar', 'id': 'jar-2'},
          },
        ),
      ).called(1);
    });
  });
}
