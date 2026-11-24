import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/core/strings.dart';
import 'package:smart_jars/data/models/otp_challenge.dart';
import 'package:smart_jars/data/repositories/otp_repository.dart';

import '../helpers/mocks.dart';

void main() {
  late MockApiClient api;
  late ApiOtpRepository repo;

  setUp(() {
    api = MockApiClient();
    repo = ApiOtpRepository(api);
  });

  test('requestOtp posts the phone and parses the challenge', () async {
    when(() => api.post('/auth/otp/request', body: any(named: 'body')))
        .thenAnswer(
          (_) async => {
            'expiresInSeconds': 300,
            'resendAfterSeconds': 30,
            'demoCode': '042917',
          },
        );

    final challenge = await repo.requestOtp(' 0912345678 ');

    expect(challenge, testChallenge);
    verify(() => api.post('/auth/otp/request', body: {'phone': '0912345678'}))
        .called(1);
  });

  test('challenge without demoCode (real SMS gateway)', () async {
    when(() => api.post('/auth/otp/request', body: any(named: 'body')))
        .thenAnswer(
          (_) async => {'expiresInSeconds': 300, 'resendAfterSeconds': 30},
        );
    expect((await repo.requestOtp('0912345678')).demoCode, isNull);
  });

  test('verifyOtp posts phone and code', () async {
    when(() => api.post('/auth/otp/verify', body: any(named: 'body')))
        .thenAnswer((_) async => {'verified': true});

    await repo.verifyOtp(phone: '0912345678', code: '042917');

    verify(
      () => api.post(
        '/auth/otp/verify',
        body: {'phone': '0912345678', 'code': '042917'},
      ),
    ).called(1);
  });

  test('verifyOtp propagates API errors', () async {
    when(() => api.post('/auth/otp/verify', body: any(named: 'body')))
        .thenThrow(const ApiException('otp_invalid', statusCode: 400));
    await expectLater(
      repo.verifyOtp(phone: '0912345678', code: '000000'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'otp_invalid')),
    );
  });

  test('OtpChallenge toMap/fromMap round-trip', () {
    expect(OtpChallenge.fromMap(testChallenge.toMap()), testChallenge);
  });

  group('forgot password', () {
    test(
      'requestPasswordReset posts the phone; demoCode is optional',
      () async {
        when(
          () => api.post(
            '/auth/forgot-password/request',
            body: any(named: 'body'),
          ),
        ).thenAnswer(
          (_) async => {
            'message': 'Nếu số điện thoại đã đăng ký, mã xác minh đã được gửi.',
            'expiresInSeconds': 300,
            'resendAfterSeconds': 60,
          },
        );
        final challenge = await repo.requestPasswordReset(' 0912345678 ');
        expect(challenge.demoCode, isNull);
        expect(challenge.resendAfter, const Duration(seconds: 60));
        verify(
          () => api.post(
            '/auth/forgot-password/request',
            body: {'phone': '0912345678'},
          ),
        ).called(1);
      },
    );

    test(
      'resetPassword posts phone, code and the new password as typed',
      () async {
        when(
          () =>
              api.post('/auth/forgot-password/reset', body: any(named: 'body')),
        ).thenAnswer((_) async => {'reset': true});
        await repo.resetPassword(
          phone: '0912345678',
          otp: ' 042917 ',
          newPassword: ' matkhau9 ',
        );
        verify(
          () => api.post(
            '/auth/forgot-password/reset',
            body: {
              'phone': '0912345678',
              'otp': '042917',
              'newPassword': ' matkhau9 ',
            },
          ),
        ).called(1);
      },
    );

    test('errors are passed through', () async {
      when(
        () => api.post('/auth/forgot-password/reset', body: any(named: 'body')),
      ).thenThrow(const ApiException('too_many_attempts', statusCode: 429));
      expect(
        () =>
            repo.resetPassword(phone: '0912345678', otp: '1', newPassword: 'x'),
        throwsA(isA<ApiException>()),
      );
    });

    test('new error codes are translated', () {
      const generic = 'Đã có lỗi xảy ra. Vui lòng thử lại.';
      for (final code in [
        'too_many_attempts',
        'rate_limited',
        'weak_password',
        'reset_failed',
        'token_revoked',
      ]) {
        expect(
          S.errorMessage(AppException(code)),
          isNot(generic),
          reason: code,
        );
      }
    });
  });
}
