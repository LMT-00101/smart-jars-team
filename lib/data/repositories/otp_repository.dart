import '../models/otp_challenge.dart';
import '../services/api_client.dart';

/// Sign-up phone verification (simulated SMS OTP). Public endpoints: no token.
abstract class OtpRepository {
  /// `POST /auth/otp/request`. Throws `ApiException` (`phone_taken`, `otp_resend_too_soon`...).
  Future<OtpChallenge> requestOtp(String phone);

  /// `POST /auth/otp/verify`. Throws `ApiException` (`otp_invalid`, `otp_expired`,
  /// `otp_too_many_attempts`, `otp_not_requested`).
  Future<void> verifyOtp({required String phone, required String code});

  /// `POST /auth/forgot-password/request`: same answer whether the number is
  /// registered or not; `demoCode` only when a code was sent (mock SMS).
  /// Throws `ApiException` (`rate_limited` with `retryAfter`).
  Future<OtpChallenge> requestPasswordReset(String phone);

  /// `POST /auth/forgot-password/reset`. Throws `ApiException`
  /// (`otp_invalid`, `otp_expired`, `too_many_attempts`, `weak_password`,
  /// `reset_failed`).
  Future<void> resetPassword({
    required String phone,
    required String otp,
    required String newPassword,
  });
}

class ApiOtpRepository implements OtpRepository {
  ApiOtpRepository(this._api);

  final ApiClient _api;

  @override
  Future<OtpChallenge> requestOtp(String phone) async {
    final json = await _api.post(
      '/auth/otp/request',
      body: {'phone': phone.trim()},
    );
    return OtpChallenge.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<void> verifyOtp({required String phone, required String code}) async {
    await _api.post(
      '/auth/otp/verify',
      body: {'phone': phone.trim(), 'code': code.trim()},
    );
  }

  @override
  Future<OtpChallenge> requestPasswordReset(String phone) async {
    final json = await _api.post(
      '/auth/forgot-password/request',
      body: {'phone': phone.trim()},
    );
    return OtpChallenge.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<void> resetPassword({
    required String phone,
    required String otp,
    required String newPassword,
  }) async {
    await _api.post(
      '/auth/forgot-password/reset',
      body: {
        'phone': phone.trim(),
        'otp': otp.trim(),
        'newPassword': newPassword,
      },
    );
  }
}
