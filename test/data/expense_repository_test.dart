import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/data/repositories/expense_repository.dart';
import 'package:smart_jars/features/expenses/screens/expense_screen.dart';

import '../helpers/mocks.dart';

void main() {
  late MockApiClient api;
  late ApiExpenseRepository repo;

  final txJson = {
    'id': 'tx-9',
    'code': 'SJ261121ZZZZZZ',
    'type': 'expense',
    'title': 'Chi tiêu Ăn uống',
    'amount': 45000,
    'direction': 'out',
    'status': 'success',
    'createdAt': '2026-11-20T05:00:00.000Z',
    'source': {'kind': 'jar', 'id': 'jar-1', 'label': 'Thiết yếu'},
    'target': {'kind': 'merchant', 'id': null, 'label': 'Ăn uống'},
    'category': 'food',
    'note': 'Phở',
    'receiptId': null,
  };

  setUp(() {
    api = MockApiClient();
    repo = ApiExpenseRepository(api);
    when(() => api.post('/expenses', body: any(named: 'body')))
        .thenAnswer((_) async => txJson);
  });

  test('sends jar, amount, category, trimmed note and UTC spentAt', () async {
    final spentAt = DateTime.utc(2026, 11, 20, 5);
    final tx = await repo.recordExpense(
      jarId: 'jar-1',
      amount: 45000,
      category: 'food',
      note: ' Phở ',
      spentAt: spentAt,
    );

    expect(tx.type, 'expense');
    expect(tx.category, 'food');
    verify(
      () => api.post(
        '/expenses',
        body: {
          'jarId': 'jar-1',
          'amount': 45000,
          'category': 'food',
          'note': 'Phở',
          'spentAt': '2026-11-20T05:00:00.000Z',
        },
      ),
    ).called(1);
  });

  test('omits empty note and missing spentAt', () async {
    await repo.recordExpense(
      jarId: 'jar-1',
      amount: 1000,
      category: 'other',
      note: '',
    );
    verify(
      () => api.post(
        '/expenses',
        body: {'jarId': 'jar-1', 'amount': 1000, 'category': 'other'},
      ),
    ).called(1);
  });

  group('spentAtFor', () {
    final now = DateTime(2026, 11, 21, 15, 30);

    test('today → null (server uses now)', () {
      expect(spentAtFor(DateTime(2026, 11, 21), now), isNull);
    });

    test('another day → noon local time', () {
      expect(
        spentAtFor(DateTime(2026, 11, 19), now),
        DateTime(2026, 11, 19, 12),
      );
    });
  });
}
