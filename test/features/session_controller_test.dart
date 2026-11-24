import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/data/models/user_profile.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/data/repositories/auth_repository.dart';
import 'package:smart_jars/features/auth/providers.dart';

import '../helpers/mocks.dart';

const _phone = '0912345678';
const _authEmail = '0912345678@smartjars.example.com';

void main() {
  late MockAuthRepository auth;
  late MockUserRepository users;
  late ProviderContainer container;

  setUp(() {
    auth = signedOutAuth();
    users = MockUserRepository();
    container = ProviderContainer.test(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        userRepositoryProvider.overrideWithValue(users),
      ],
    );
  });

  SessionController session() => container.read(sessionProvider.notifier);
  SessionStatus status() => container.read(sessionProvider).status;

  When<Future<void>> stubRegister() => when(
    () => auth.register(
      email: any(named: 'email'),
      password: any(named: 'password'),
    ),
  );
  When<Future<void>> stubSignIn() => when(
    () => auth.signIn(
      email: any(named: 'email'),
      password: any(named: 'password'),
    ),
  );
  When<Future<UserProfile>> stubCreateProfile() => when(
    () => users.createProfile(
      displayName: any(named: 'displayName'),
      phone: any(named: 'phone'),
      email: any(named: 'email'),
    ),
  );

  Future<void> register() => session().register(
    displayName: 'A',
    phone: _phone,
    email: 'a@gmail.com',
    password: 'matkhau1',
  );

  test('starts unknown', () {
    expect(status(), SessionStatus.unknown);
  });

  group('restore', () {
    test('no Firebase user → signedOut', () async {
      await session().restore();
      expect(status(), SessionStatus.signedOut);
      verifyNever(() => users.getMe());
    });

    test('Firebase user with profile → signedIn', () async {
      when(() => auth.currentUser).thenReturn(const AuthUser(uid: 'uid-1'));
      when(() => users.getMe()).thenAnswer((_) async => testProfile);

      await session().restore();

      expect(status(), SessionStatus.signedIn);
      expect(container.read(sessionProvider).profile, testProfile);
    });

    test('profile missing (404) → signs out', () async {
      when(() => auth.currentUser).thenReturn(const AuthUser(uid: 'uid-1'));
      when(() => users.getMe())
          .thenThrow(const ApiException('user_not_found', statusCode: 404));

      await session().restore();

      expect(status(), SessionStatus.signedOut);
      verify(() => auth.signOut()).called(1);
    });

    test('network error is rethrown (splash shows retry)', () async {
      when(() => auth.currentUser).thenReturn(const AuthUser(uid: 'uid-1'));
      when(() => users.getMe()).thenThrow(const NetworkException());

      await expectLater(session().restore(), throwsA(isA<NetworkException>()));
      expect(status(), SessionStatus.unknown);
      verifyNever(() => auth.signOut());
    });
  });

  group('signIn (phone + password)', () {
    test('signs in to Firebase with the internal email of the phone', () async {
      stubSignIn().thenAnswer((_) async {});
      when(() => users.getMe()).thenAnswer((_) async => testProfile);

      await session().signIn(phone: _phone, password: 'x');

      expect(status(), SessionStatus.signedIn);
      verify(() => auth.signIn(email: _authEmail, password: 'x')).called(1);
    });

    test('wrong phone or password propagates invalid_credentials', () async {
      stubSignIn().thenThrow(const AuthException('invalid_credentials'));

      await expectLater(
        session().signIn(phone: _phone, password: 'x'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            'invalid_credentials',
          ),
        ),
      );
      expect(status(), SessionStatus.unknown);
    });

    test(
      'account without profile is reported as invalid_credentials',
      () async {
        stubSignIn().thenAnswer((_) async {});
        when(() => users.getMe())
            .thenThrow(const ApiException('user_not_found', statusCode: 404));

        await expectLater(
          session().signIn(phone: _phone, password: 'x'),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              'invalid_credentials',
            ),
          ),
        );
        verify(() => auth.signOut()).called(1);
      },
    );

    test('server errors are kept as is and sign out', () async {
      stubSignIn().thenAnswer((_) async {});
      when(() => users.getMe()).thenThrow(const NetworkException());

      await expectLater(
        session().signIn(phone: _phone, password: 'x'),
        throwsA(isA<NetworkException>()),
      );
      verify(() => auth.signOut()).called(1);
    });
  });

  group('register', () {
    test('creates the internal Firebase account, then the profile with the real email', () async {
      stubRegister().thenAnswer((_) async {});
      stubCreateProfile().thenAnswer((_) async => testProfile);

      await register();

      expect(status(), SessionStatus.signedIn);
      verify(() => auth.register(email: _authEmail, password: 'matkhau1'))
          .called(1);
      verify(
        () => users.createProfile(
          displayName: 'A',
          phone: _phone,
          email: 'a@gmail.com',
        ),
      ).called(1);
    });

    test('profile error rolls back the new Firebase account', () async {
      stubRegister().thenAnswer((_) async {});
      stubCreateProfile().thenThrow(
        const ApiException('phone_not_verified', statusCode: 403),
      );

      await expectLater(
        register(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'phone_not_verified',
          ),
        ),
      );
      verify(() => auth.deleteCurrentUser()).called(1);
      verify(() => auth.signOut()).called(1);
      expect(status(), isNot(SessionStatus.signedIn));
    });

    test(
      'existing internal account with the right password resumes the sign-up',
      () async {
        stubRegister().thenThrow(const AuthException('email_in_use'));
        stubSignIn().thenAnswer((_) async {});
        stubCreateProfile().thenAnswer((_) async => testProfile);

        await register();

        expect(status(), SessionStatus.signedIn);
        verify(() => auth.signIn(email: _authEmail, password: 'matkhau1'))
            .called(1);
        verifyNever(() => auth.deleteCurrentUser());
      },
    );

    test(
      'existing internal account with another password → email_in_use',
      () async {
        stubRegister().thenThrow(const AuthException('email_in_use'));
        stubSignIn().thenThrow(const AuthException('invalid_credentials'));

        await expectLater(
          register(),
          throwsA(
            isA<AuthException>().having((e) => e.code, 'code', 'email_in_use'),
          ),
        );
        verifyNever(
          () => users.createProfile(
            displayName: any(named: 'displayName'),
            phone: any(named: 'phone'),
            email: any(named: 'email'),
          ),
        );
      },
    );

    test(
      'resumed sign-up failing does not delete the existing account',
      () async {
        stubRegister().thenThrow(const AuthException('email_in_use'));
        stubSignIn().thenAnswer((_) async {});
        stubCreateProfile().thenThrow(
          const ApiException('phone_taken', statusCode: 409),
        );

        await expectLater(register(), throwsA(isA<ApiException>()));
        verifyNever(() => auth.deleteCurrentUser());
        verify(() => auth.signOut()).called(1);
      },
    );
  });

  test('signOut', () async {
    when(() => auth.currentUser).thenReturn(const AuthUser(uid: 'uid-1'));
    when(() => users.getMe()).thenAnswer((_) async => testProfile);
    await session().restore();

    await session().signOut();

    expect(status(), SessionStatus.signedOut);
    expect(container.read(sessionProvider).profile, isNull);
  });
}
