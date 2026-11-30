import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/data/models/money_transaction.dart';
import 'package:smart_jars/data/models/transfer_endpoint.dart';
import 'package:smart_jars/data/repositories/bank_transfer_repository.dart';
import 'package:smart_jars/data/repositories/linked_bank_repository.dart';
import 'package:smart_jars/data/repositories/transaction_repository.dart';

import '../helpers/mocks.dart';

void main() {
  late MockApiClient api;

  final linkedJson = {
    'id': 'bank-1',
    'bankBin': '970436',
    'bankShortName': 'Vietcombank',
    'logo': 'https://cdn.vietqr.io/img/VCB.png',
    'accountMasked': '****6789',
    'holderName': 'NGUYEN VAN A',
    'createdAt': '2026-11-21T03:00:00.000Z',
  };

  final failedTopupJson = {
    'id': 'tx-9',
    'code': 'SJ261121ABCDEF',
    'type': 'topup',
    'title': 'Nạp tiền vào Ví từ Vietcombank',
    'amount': 60000000,
    'direction': 'in',
    'status': 'failed',
    'createdAt': '2026-11-21T03:00:00.000Z',
    'source': {'kind': 'bank', 'id': 'bank-1', 'label': 'Vietcombank ****6789'},
    'target': {'kind': 'wallet', 'id': null, 'label': 'Ví'},
    'category': null,
    'note': null,
    'receiptId': null,
    'failureReason': 'bank_limit_exceeded',
  };

  setUp(() => api = MockApiClient());

  group('LinkedBankRepository', () {
    late ApiLinkedBankRepository repo;
    setUp(() => repo = ApiLinkedBankRepository(api));

    test('listLinkedBanks parses items; label = short name + masked', () async {
      when(() => api.get('/linked-banks'))
          .thenAnswer((_) async => [linkedJson]);
      final banks = await repo.listLinkedBanks();
      expect(banks.single.label, 'Vietcombank ****6789');
      expect(banks.single.createdAt, DateTime.utc(2026, 11, 21, 3));
      expect(banks.single.toMap(), linkedJson);
    });

    test('linkBank sends the bank, digits only and trimmed holder', () async {
      when(() => api.post('/linked-banks', body: any(named: 'body')))
          .thenAnswer((_) async => linkedJson);
      final linked = await repo.linkBank(
        bank: testBank,
        accountNumber: '0123 456 789',
        holderName: '  NGUYEN VAN A ',
      );
      expect(linked.id, 'bank-1');
      verify(
        () => api.post(
          '/linked-banks',
          body: {
            'bankBin': '970436',
            'bankShortName': 'Vietcombank',
            'logo': 'https://cdn.vietqr.io/img/VCB.png',
            'accountNumber': '0123456789',
            'holderName': 'NGUYEN VAN A',
          },
        ),
      ).called(1);
    });

    test('unlinkBank encodes the id', () async {
      when(() => api.delete(any())).thenAnswer((_) async => null);
      await repo.unlinkBank('a/b');
      verify(() => api.delete('/linked-banks/a%2Fb')).called(1);
    });
  });

  group('BankTransferRepository', () {
    late ApiBankTransferRepository repo;
    setUp(() {
      repo = ApiBankTransferRepository(api);
      when(() => api.post(any(), body: any(named: 'body')))
          .thenAnswer((_) async => failedTopupJson);
    });

    test('topup posts to /topups and keeps failureReason', () async {
      final tx = await repo.topup(
        linkedBankId: 'bank-1',
        to: const WalletEndpoint(),
        amount: 60000000,
        note: '  ',
      );
      expect(tx.isFailed, isTrue);
      expect(tx.failureReason, 'bank_limit_exceeded');
      verify(
        () => api.post(
          '/topups',
          body: {
            'linkedBankId': 'bank-1',
            'to': {'kind': 'wallet'},
            'amount': 60000000,
          },
        ),
      ).called(1);
    });

    test('withdraw posts to /withdrawals', () async {
      await repo.withdraw(
        from: const JarEndpoint('jar-2'),
        linkedBankId: 'bank-1',
        amount: 100000,
        note: 'Về thẻ',
      );
      verify(
        () => api.post(
          '/withdrawals',
          body: {
            'from': {'kind': 'jar', 'id': 'jar-2'},
            'linkedBankId': 'bank-1',
            'amount': 100000,
            'note': 'Về thẻ',
          },
        ),
      ).called(1);
    });
  });

  group('TransactionRepository', () {
    late ApiTransactionRepository repo;
    setUp(() => repo = ApiTransactionRepository(api));

    final historyJson = {
      'month': '2026-11',
      'totalSpent': 150000,
      'previousMonth': '2026-10',
      'previousTotalSpent': 200000,
      'changePercent': -25,
      'items': [failedTopupJson],
    };

    test('history without month uses the current month', () async {
      when(() => api.get('/transactions')).thenAnswer((_) async => historyJson);
      final history = await repo.history();
      expect(history.month, '2026-11');
      expect(history.monthNumber, 11);
      expect(history.totalSpent, 150000);
      expect(history.previousTotalSpent, 200000);
      expect(history.changePercent, -25.0);
      expect(history.items.single.failureReason, 'bank_limit_exceeded');
    });

    test('history with month; null changePercent', () async {
      when(() => api.get('/transactions?month=2026-10')).thenAnswer(
        (_) async => {...historyJson, 'changePercent': null, 'items': []},
      );
      final history = await repo.history(month: '2026-10');
      expect(history.changePercent, isNull);
      expect(history.items, isEmpty);
    });

    test('getTransaction encodes the id', () async {
      when(() => api.get('/transactions/tx%2F9'))
          .thenAnswer((_) async => failedTopupJson);
      final tx = await repo.getTransaction('tx/9');
      expect(tx, MoneyTransaction.fromMap(failedTopupJson));
      expect(tx.toMap()['failureReason'], 'bank_limit_exceeded');
    });
  });
}
