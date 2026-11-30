import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/data/models/app_notification.dart';
import 'package:smart_jars/data/models/transfer_request.dart';
import 'package:smart_jars/data/repositories/notification_repository.dart';
import 'package:smart_jars/data/repositories/transaction_repository.dart';
import 'package:smart_jars/data/repositories/transfer_repository.dart';
import 'package:smart_jars/data/services/prefs_service.dart';

import '../helpers/mocks.dart';

void main() {
  late MockApiClient api;

  Map<String, dynamic> txJson({
    String type = 'p2pOut',
    String status = 'success',
    String? failureReason,
  }) => {
    'id': 'tx-1',
    'code': 'SJ261122ABCDEF',
    'type': type,
    'title': 'Chuyển tiền đến Trần Thị B',
    'amount': 100000,
    'direction': 'out',
    'status': status,
    'createdAt': '2026-11-22T03:00:00.000Z',
    'source': {'kind': 'wallet', 'id': null, 'label': 'Ví'},
    'target': {'kind': 'user', 'id': '0987654321', 'label': 'Trần Thị B'},
    'category': null,
    'note': null,
    'receiptId': null,
    'failureReason': failureReason,
  };

  final notificationJson = {
    'id': 'n-1',
    'title': 'Nhận tiền',
    'body': 'Bạn nhận 200.000 đ từ Trần Thị B (0987654321).',
    'read': false,
    'createdAt': '2026-11-22T03:00:00.000Z',
    'txId': 'tx-9',
  };

  setUp(() => api = MockApiClient());

  group('Transfer models', () {
    test('sources and targets serialize as the API expects', () {
      expect(const WalletSource().toMap(), {'kind': 'wallet'});
      expect(const JarSource('jar-2').toMap(), {'kind': 'jar', 'id': 'jar-2'});
      expect(const CardSource('bank-1').toMap(), {
        'kind': 'bank',
        'linkedBankId': 'bank-1',
      });
      expect(const UserTarget('0987654321').toMap(), {
        'kind': 'user',
        'accountNo': '0987654321',
      });
      expect(
        const BankTarget(
          bankBin: '970418',
          bankShortName: 'BIDV',
          accountNumber: '1234567890123',
          holderName: 'TRAN THI B',
        ).toMap(),
        {
          'kind': 'bank',
          'bankBin': '970418',
          'bankShortName': 'BIDV',
          'accountNumber': '1234567890123',
          'holderName': 'TRAN THI B',
        },
      );
      expect(const JarSource('a'), const JarSource('a'));
      expect(const CardSource('a'), isNot(const JarSource('a')));
    });
  });

  group('TransferRepository', () {
    late ApiTransferRepository repo;
    setUp(() => repo = ApiTransferRepository(api));

    test('posts from/to/amount and the trimmed note', () async {
      when(() => api.post('/transfers', body: any(named: 'body')))
          .thenAnswer((_) async => txJson());

      final tx = await repo.transfer(
        from: const JarSource('jar-2'),
        to: const UserTarget('0987654321'),
        amount: 100000,
        note: '  Trả tiền ăn ',
      );

      expect(tx.type, 'p2pOut');
      expect(tx.target.label, 'Trần Thị B');
      verify(
        () => api.post(
          '/transfers',
          body: {
            'from': {'kind': 'jar', 'id': 'jar-2'},
            'to': {'kind': 'user', 'accountNo': '0987654321'},
            'amount': 100000,
            'note': 'Trả tiền ăn',
          },
        ),
      ).called(1);
    });

    test('an empty note is not sent; failed transfers are returned', () async {
      when(() => api.post('/transfers', body: any(named: 'body'))).thenAnswer(
        (_) async => txJson(
          type: 'bankTransfer',
          status: 'failed',
          failureReason: 'bank_limit_exceeded',
        ),
      );
      const target = BankTarget(
        bankBin: '970418',
        bankShortName: 'BIDV',
        accountNumber: '1234567890123',
        holderName: 'TRAN THI B',
      );

      final tx = await repo.transfer(
        from: const CardSource('bank-1'),
        to: target,
        amount: 60000000,
        note: '   ',
      );

      expect(tx.isFailed, isTrue);
      expect(tx.failureReason, 'bank_limit_exceeded');
      verify(
        () => api.post(
          '/transfers',
          body: {
            'from': {'kind': 'bank', 'linkedBankId': 'bank-1'},
            'to': target.toMap(),
            'amount': 60000000,
          },
        ),
      ).called(1);
    });

    test('API errors propagate as AppException', () async {
      when(() => api.post('/transfers', body: any(named: 'body')))
          .thenThrow(const ApiException('self_transfer', statusCode: 400));
      expect(
        () => repo.transfer(
          from: const WalletSource(),
          to: const UserTarget('0912345678'),
          amount: 1000,
        ),
        throwsA(
          isA<AppException>().having((e) => e.code, 'code', 'self_transfer'),
        ),
      );
    });
  });

  group('NotificationRepository', () {
    late ApiNotificationRepository repo;
    setUp(() => repo = ApiNotificationRepository(api));

    test('list parses items and the unread count', () async {
      when(() => api.get('/notifications?limit=50')).thenAnswer(
        (_) async => {
          'unreadCount': 3,
          'items': [notificationJson],
        },
      );
      final list = await repo.list();
      expect(list.unreadCount, 3);
      expect(list.items.single, testNotification('n-1', txId: 'tx-9'));
    });

    test('markRead encodes the id; readAll returns the count', () async {
      when(() => api.post('/notifications/a%2Fb/read'))
          .thenAnswer((_) async => {...notificationJson, 'read': true});
      when(() => api.post('/notifications/read-all'))
          .thenAnswer((_) async => {'updated': 4});

      expect((await repo.markRead('a/b')).read, isTrue);
      expect(await repo.readAll(), 4);
    });
  });

  group('NotificationList', () {
    final list = NotificationList(
      unreadCount: 2,
      items: [
        testNotification('a'),
        testNotification('b'),
        testNotification('c', read: true),
      ],
    );

    test('markRead decrements once, only for unread items', () {
      final once = list.markRead('a');
      expect(once.unreadCount, 1);
      expect(once.items.first.read, isTrue);
      expect(once.markRead('a').unreadCount, 1);
      expect(list.markRead('c').unreadCount, 2);
      expect(list.markRead('missing').unreadCount, 2);
    });

    test('markAllRead', () {
      final all = list.markAllRead();
      expect(all.unreadCount, 0);
      expect(all.items.every((n) => n.read), isTrue);
    });

    test('AppNotification round-trips through toMap', () {
      final n = testNotification('x', txId: 'tx-1');
      expect(AppNotification.fromMap(n.toMap()), n);
    });
  });

  group('TransactionRepository.search', () {
    test('encodes the trimmed keyword and parses items', () async {
      final repo = ApiTransactionRepository(api);
      when(
        () => api.get(
          '/transactions/search?q=chuy%E1%BB%83n+ti%E1%BB%81n&limit=50',
        ),
      ).thenAnswer(
        (_) async => {
          'query': 'chuyển tiền',
          'items': [txJson()],
        },
      );
      final items = await repo.search('  chuyển tiền ');
      expect(items.single.id, 'tx-1');
    });
  });

  group('PrefsService.recentSearches', () {
    test('newest first, no duplicates (ignoring case), at most 10', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = PrefsService(await SharedPreferences.getInstance());
      expect(prefs.recentSearches, isEmpty);

      await prefs.addRecentSearch(' du lịch ');
      await prefs.addRecentSearch('   ');
      await prefs.addRecentSearch('Vietcombank');
      await prefs.addRecentSearch('Du Lịch');
      expect(prefs.recentSearches, ['Du Lịch', 'Vietcombank']);

      for (var i = 0; i < 12; i++) {
        await prefs.addRecentSearch('k$i');
      }
      expect(prefs.recentSearches, hasLength(PrefsService.maxRecentSearches));
      expect(prefs.recentSearches.first, 'k11');

      await prefs.clearRecentSearches();
      expect(prefs.recentSearches, isEmpty);
    });
  });
}
