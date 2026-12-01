import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/data/models/jar.dart';
import 'package:smart_jars/data/models/money_transaction.dart';
import 'package:smart_jars/data/models/transfer_endpoint.dart';
import 'package:smart_jars/data/repositories/jar_repository.dart';

import '../helpers/mocks.dart';

void main() {
  late MockApiClient api;
  late ApiJarRepository repo;

  final jarJson = {
    'id': 'jar-1',
    'name': 'Du lịch',
    'icon': 'travel',
    'color': '#0277BD',
    'balance': 200000,
    'isSavings': true,
    'order': 2,
    'createdAt': '2026-11-21T10:00:00.000Z',
  };

  final txJson = {
    'id': 'tx-1',
    'code': 'SJ261121K7Q2ZD',
    'type': 'jarTransfer',
    'title': 'Chuyển từ Ví sang hũ Du lịch',
    'amount': 200000,
    'direction': 'internal',
    'status': 'success',
    'createdAt': '2026-11-21T03:00:00.000Z',
    'source': {'kind': 'wallet', 'id': null, 'label': 'Ví'},
    'target': {'kind': 'jar', 'id': 'jar-1', 'label': 'Du lịch'},
    'category': null,
    'note': 'Đi Đà Lạt',
    'receiptId': null,
  };

  setUp(() {
    api = MockApiClient();
    repo = ApiJarRepository(api);
  });

  test('listJars parses the array', () async {
    when(() => api.get('/jars')).thenAnswer(
      (_) async => [
        jarJson,
        {...jarJson, 'id': 'jar-2', 'name': 'Khẩn cấp', 'order': 3},
      ],
    );
    final jars = await repo.listJars();
    expect(jars.map((j) => j.id), ['jar-1', 'jar-2']);
    expect(jars.first.balance, 200000);
    expect(jars.first.isSavings, isTrue);
    expect(jars.first.createdAt, DateTime.utc(2026, 11, 21, 10));
  });

  test('createJar posts the trimmed name and style', () async {
    when(() => api.post('/jars', body: any(named: 'body')))
        .thenAnswer((_) async => jarJson);

    final jar = await repo.createJar(
      name: '  Du lịch ',
      icon: 'travel',
      color: '#0277BD',
      isSavings: true,
    );

    expect(jar, Jar.fromMap(jarJson));
    verify(
      () => api.post(
        '/jars',
        body: {
          'name': 'Du lịch',
          'icon': 'travel',
          'color': '#0277BD',
          'isSavings': true,
        },
      ),
    ).called(1);
  });

  test('updateJar only sends the given fields', () async {
    when(() => api.patch(any(), body: any(named: 'body')))
        .thenAnswer((_) async => jarJson);

    await repo.updateJar('jar-1', name: ' Mới ');
    verify(() => api.patch('/jars/jar-1', body: {'name': 'Mới'})).called(1);

    await repo.updateJar('jar-1', color: '#000000', isSavings: false);
    verify(
      () => api.patch(
        '/jars/jar-1',
        body: {'color': '#000000', 'isSavings': false},
      ),
    ).called(1);
  });

  test('deleteJar calls DELETE /jars/{id} (id encoded)', () async {
    when(() => api.delete(any())).thenAnswer((_) async => null);
    await repo.deleteJar('a b');
    verify(() => api.delete('/jars/a%20b')).called(1);
  });

  test('deleteJar propagates 409 jar_not_empty', () async {
    when(() => api.delete('/jars/jar-1'))
        .thenThrow(const ApiException('jar_not_empty', statusCode: 409));
    await expectLater(
      repo.deleteJar('jar-1'),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'jar_not_empty'),
      ),
    );
  });

  test('transfer sends wallet/jar endpoints and the trimmed note', () async {
    when(() => api.post('/jars/transfers', body: any(named: 'body')))
        .thenAnswer((_) async => txJson);

    final tx = await repo.transfer(
      from: const WalletEndpoint(),
      to: const JarEndpoint('jar-1'),
      amount: 200000,
      note: ' Đi Đà Lạt ',
    );

    expect(tx, MoneyTransaction.fromMap(txJson));
    expect(tx.source, const TxParty(kind: 'wallet', label: 'Ví'));
    expect(tx.isSuccess, isTrue);
    verify(
      () => api.post(
        '/jars/transfers',
        body: {
          'from': {'kind': 'wallet'},
          'to': {'kind': 'jar', 'id': 'jar-1'},
          'amount': 200000,
          'note': 'Đi Đà Lạt',
        },
      ),
    ).called(1);
  });

  test('transfer omits an empty note', () async {
    when(() => api.post('/jars/transfers', body: any(named: 'body')))
        .thenAnswer((_) async => txJson);

    await repo.transfer(
      from: const JarEndpoint('jar-1'),
      to: const WalletEndpoint(),
      amount: 1000,
      note: '   ',
    );
    verify(
      () => api.post(
        '/jars/transfers',
        body: {
          'from': {'kind': 'jar', 'id': 'jar-1'},
          'to': {'kind': 'wallet'},
          'amount': 1000,
        },
      ),
    ).called(1);
  });

  test('transfer propagates 400 insufficient_balance', () async {
    when(() => api.post('/jars/transfers', body: any(named: 'body')))
        .thenThrow(const ApiException('insufficient_balance', statusCode: 400));
    await expectLater(
      repo.transfer(
        from: const WalletEndpoint(),
        to: const JarEndpoint('jar-1'),
        amount: 1,
      ),
      throwsA(
        isA<ApiException>().having(
          (e) => e.code,
          'code',
          'insufficient_balance',
        ),
      ),
    );
  });

  group('models', () {
    test('Jar toMap/fromMap round-trip and copyWith', () {
      final jar = Jar.fromMap(jarJson);
      expect(Jar.fromMap(jar.toMap()), jar);
      final renamed = jar.copyWith(name: 'X', balance: 5);
      expect(renamed.name, 'X');
      expect(renamed.balance, 5);
      expect(renamed.id, jar.id);
    });

    test('MoneyTransaction toMap/fromMap round-trip', () {
      final tx = MoneyTransaction.fromMap(txJson);
      expect(MoneyTransaction.fromMap(tx.toMap()), tx);
      expect(tx.createdAt, DateTime.utc(2026, 11, 21, 3));
      expect(tx.target.id, 'jar-1');
      expect(tx.category, isNull);
    });

    test('TransferEndpoint equality and maps', () {
      expect(const JarEndpoint('a'), const JarEndpoint('a'));
      expect(const JarEndpoint('a') == const JarEndpoint('b'), isFalse);
      expect(const WalletEndpoint(), const WalletEndpoint());
      expect(const WalletEndpoint().toMap(), {'kind': 'wallet'});
    });
  });

  test(
    'sweep calls POST /jars/sweep with the ids and parses the result',
    () async {
      when(() => api.post('/jars/sweep', body: any(named: 'body'))).thenAnswer(
        (_) async => {
          'total': 850001,
          'items': [
            {'jarId': 'jar-1', 'jarName': 'Thiết yếu', 'amount': 600000},
            {'jarId': 'jar-2', 'jarName': 'Du lịch', 'amount': 250001},
          ],
          'transactions': [txJson],
        },
      );
      final result = await repo.sweep(['jar-1', 'jar-2']);
      verify(
        () => api.post(
          '/jars/sweep',
          body: {
            'jarIds': ['jar-1', 'jar-2'],
          },
        ),
      ).called(1);
      expect(result.total, 850001);
      expect(result.items.map((i) => i.amount), [600000, 250001]);
      expect(result.items.first.jarName, 'Thiết yếu');
      expect(result.transactions, hasLength(1));
    },
  );
}
