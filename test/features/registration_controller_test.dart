import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/data/models/otp_challenge.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/auth/providers.dart';

import '../helpers/mocks.dart';

const _draft = RegistrationDraft(
  displayName: 'A',
  phone: '0912345678',
  email: 'a@gmail.com',
  password: 'matkhau1',
);

void main() {
  late MockAuthRepository auth;
  late MockUserRepository users;
  late MockOtpRepository otp;
  late ProviderContainer container;
  late DateTime now;

  setUp(() {
    auth = signedOutAuth();
    users = MockUserRepository();
    otp = MockOtpRepository();
    now = DateTime(2026, 11, 21, 10);
    container = ProviderContainer.test(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        userRepositoryProvider.overrideWithValue(users),
        otpRepositoryProvider.overrideWithValue(otp),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    when(() => otp.requestOtp(any())).thenAnswer((_) async => testChallenge);
    when(
      () => otp.verifyOtp(
        phone: any(named: 'phone'),
        code: any(named: 'code'),
      ),
    ).thenAnswer((_) async {});
  });

  RegistrationController registration() =>
      container.read(registrationProvider.notifier);

  test('start requests an OTP and keeps the draft', () async {
    final challenge = await registration().start(_draft);

    expect(challenge, testChallenge);
    final state = container.read(registrationProvider);
    expect(state.draft?.phone, '0912345678');
    expect(state.challenge, testChallenge);
    verify(() => otp.requestOtp('0912345678')).called(1);
  });

  test('start propagates phone_taken', () async {
    when(() => otp.requestOtp(any()))
        .thenThrow(const ApiException('phone_taken', statusCode: 409));
    await expectLater(
      registration().start(_draft),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'phone_taken')),
    );
    expect(container.read(registrationProvider).draft, isNull);
  });

  test('restarting with the same phone reuses a still valid code', () async {
    await registration().start(_draft);
    now = now.add(const Duration(seconds: 10));

    const edited = RegistrationDraft(
      displayName: 'B',
      phone: '0912345678',
      email: 'b@gmail.com',
      password: 'matkhau2',
    );
    await registration().start(edited);

    verify(() => otp.requestOtp(any())).called(1);
    expect(container.read(registrationProvider).draft?.displayName, 'B');
  });

  test('a different phone or an expired code requests a new OTP', () async {
    await registration().start(_draft);
    now = now.add(const Duration(minutes: 6));
    await registration().start(_draft);

    await registration().start(
      const RegistrationDraft(
        displayName: 'A',
        phone: '0987654321',
        email: 'a@gmail.com',
        password: 'matkhau1',
      ),
    );

    verify(() => otp.requestOtp('0912345678')).called(2);
    verify(() => otp.requestOtp('0987654321')).called(1);
  });

  test('resend requests a new code for the same phone', () async {
    await registration().start(_draft);
    const second = OtpChallenge(
      expiresIn: Duration(minutes: 5),
      resendAfter: Duration(seconds: 30),
      demoCode: '111111',
    );
    when(() => otp.requestOtp(any())).thenAnswer((_) async => second);

    expect(await registration().resend(), second);
    expect(container.read(registrationProvider).challenge, second);
  });

  test(
    'verifyAndRegister verifies, creates the account and clears the draft',
    () async {
      when(
        () => auth.register(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async {});
      when(
        () => users.createProfile(
          displayName: any(named: 'displayName'),
          phone: any(named: 'phone'),
          email: any(named: 'email'),
        ),
      ).thenAnswer((_) async => testProfile);
      await registration().start(_draft);

      await registration().verifyAndRegister('042917');

      verify(() => otp.verifyOtp(phone: '0912345678', code: '042917'))
          .called(1);
      verify(
        () => users.createProfile(
          displayName: 'A',
          phone: '0912345678',
          email: 'a@gmail.com',
        ),
      ).called(1);
      expect(container.read(sessionProvider).status, SessionStatus.signedIn);
      expect(container.read(registrationProvider).draft, isNull);
    },
  );

  test('wrong code: no Firebase account is created, draft is kept', () async {
    when(
      () => otp.verifyOtp(
        phone: any(named: 'phone'),
        code: any(named: 'code'),
      ),
    ).thenThrow(const ApiException('otp_invalid', statusCode: 400));
    await registration().start(_draft);

    await expectLater(
      registration().verifyAndRegister('000000'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'otp_invalid')),
    );
    verifyNever(
      () => auth.register(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );
    expect(container.read(registrationProvider).draft, isNotNull);
  });

  test('verify without a draft fails with registration_missing', () async {
    await expectLater(
      registration().verifyAndRegister('042917'),
      throwsA(
        isA<AppException>().having(
          (e) => e.code,
          'code',
          'registration_missing',
        ),
      ),
    );
  });
}
