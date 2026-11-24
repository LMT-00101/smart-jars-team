import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/data/models/account_info.dart';
import 'package:smart_jars/data/models/user_profile.dart';
import 'package:smart_jars/data/repositories/user_repository.dart';

import '../helpers/mocks.dart';

void main() {
  late MockApiClient api;
  late ApiUserRepository repo;

  final profileJson = {
    'uid': 'uid-1',
    'displayName': 'Nguyễn Văn A',
    'email': 'a@example.com',
    'phone': '0912345678',
    'accountNo': '0912345678',
    'avatarBase64': null,
    'walletBalance': 125000,
    'createdAt': '2026-11-21T10:00:00.000Z',
  };

  setUp(() {
    api = MockApiClient();
    repo = ApiUserRepository(api);
  });

  test('createProfile posts trimmed name, phone and real email', () async {
    when(() => api.post('/users', body: any(named: 'body')))
        .thenAnswer((_) async => profileJson);

    final profile = await repo.createProfile(
      displayName: '  Nguyễn Văn A ',
      phone: '0912345678',
      email: ' a@gmail.com ',
    );

    expect(profile.walletBalance, 125000);
    expect(profile.createdAt, DateTime.utc(2026, 11, 21, 10));
    verify(
      () => api.post(
        '/users',
        body: {
          'displayName': 'Nguyễn Văn A',
          'phone': '0912345678',
          'email': 'a@gmail.com',
        },
      ),
    ).called(1);
  });

  test('getMe parses the profile', () async {
    when(() => api.get('/users/me')).thenAnswer((_) async => profileJson);
    expect(await repo.getMe(), UserProfile.fromMap(profileJson));
  });

  test('getMe propagates ApiException 404', () async {
    when(() => api.get('/users/me'))
        .thenThrow(const ApiException('user_not_found', statusCode: 404));
    await expectLater(
      repo.getMe(),
      throwsA(isA<ApiException>().having((e) => e.isNotFound, '404', true)),
    );
  });

  test('updateMe only sends given fields; clearAvatar sends null', () async {
    when(() => api.patch('/users/me', body: any(named: 'body')))
        .thenAnswer((_) async => profileJson);

    await repo.updateMe(displayName: 'B');
    verify(() => api.patch('/users/me', body: {'displayName': 'B'})).called(1);

    await repo.updateMe(avatarBase64: 'abc');
    verify(() => api.patch('/users/me', body: {'avatarBase64': 'abc'}))
        .called(1);

    await repo.updateMe(clearAvatar: true);
    verify(() => api.patch('/users/me', body: {'avatarBase64': null}))
        .called(1);
  });

  test('lookupAccount calls /accounts/{accountNo}', () async {
    when(() => api.get('/accounts/0987654321')).thenAnswer(
      (_) async => {'accountNo': '0987654321', 'displayName': 'Người nhận'},
    );
    expect(
      await repo.lookupAccount(' 0987654321 '),
      const AccountInfo(accountNo: '0987654321', displayName: 'Người nhận'),
    );
  });

  group('UserProfile', () {
    test('toMap/fromMap round-trip', () {
      final p = UserProfile.fromMap(profileJson);
      expect(UserProfile.fromMap(p.toMap()), p);
    });

    test('copyWith and clearAvatar', () {
      final p = testProfile.copyWith(avatarBase64: 'x', walletBalance: 5);
      expect(p.avatarBase64, 'x');
      expect(p.walletBalance, 5);
      expect(p.copyWith(clearAvatar: true).avatarBase64, isNull);
      expect(p.uid, testProfile.uid);
    });
  });
}
