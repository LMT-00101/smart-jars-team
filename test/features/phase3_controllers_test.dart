import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/data/models/transaction_history.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/history/providers.dart';
import 'package:smart_jars/features/linked_banks/providers.dart';

import '../helpers/mocks.dart';

void main() {
  late MockLinkedBankRepository linked;
  late MockTransactionRepository transactions;
  late ProviderContainer container;

  const history = TransactionHistory(
    month: '2026-11',
    totalSpent: 0,
    previousMonth: '2026-10',
    previousTotalSpent: 0,
    items: [],
  );

  setUpAll(() => registerFallbackValue(testBank));

  setUp(() async {
    linked = MockLinkedBankRepository();
    transactions = MockTransactionRepository();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        linkedBankRepositoryProvider.overrideWithValue(linked),
        transactionRepositoryProvider.overrideWithValue(transactions),
      ],
    );
  });

  group('linkedBanksProvider', () {
    test('link reloads the list and returns the new bank', () async {
      var calls = 0;
      when(() => linked.listLinkedBanks())
          .thenAnswer((_) async => calls++ == 0 ? [] : [testLinkedBank]);
      when(
        () => linked.linkBank(
          bank: any(named: 'bank'),
          accountNumber: any(named: 'accountNumber'),
          holderName: any(named: 'holderName'),
        ),
      ).thenAnswer((_) async => testLinkedBank);

      expect(await container.read(linkedBanksProvider.future), isEmpty);
      final result = await container
          .read(linkedBanksProvider.notifier)
          .link(
            bank: testBank,
            accountNumber: '0123456789',
            holderName: 'NGUYEN VAN A',
          );
      expect(result, testLinkedBank);
      expect(container.read(linkedBanksProvider).value, [testLinkedBank]);
    });

    test('a server error is rethrown and the list is kept', () async {
      when(() => linked.listLinkedBanks())
          .thenAnswer((_) async => [testLinkedBank]);
      when(
        () => linked.unlinkBank(any()),
      ).thenThrow(const ApiException('linked_bank_not_found', statusCode: 404));
      await container.read(linkedBanksProvider.future);
      await expectLater(
        container.read(linkedBanksProvider.notifier).unlink('nope'),
        throwsA(isA<ApiException>()),
      );
      expect(container.read(linkedBanksProvider).value, [testLinkedBank]);
    });
  });

  group('historyProvider', () {
    test('loads the current month and refreshes', () async {
      when(() => transactions.history()).thenAnswer((_) async => history);
      expect(await container.read(historyProvider.future), history);
      await container.read(historyProvider.notifier).refresh();
      verify(() => transactions.history()).called(2);
    });

    test('a load error settles as AsyncError', () async {
      when(() => transactions.history()).thenThrow(const NetworkException());
      await expectLater(
        container.read(historyProvider.future),
        throwsA(isA<NetworkException>()),
      );
      expect(container.read(historyProvider).hasError, isTrue);
    });
  });
}
