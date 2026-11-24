/// Base class for errors shown to the user. [code] is a stable English code
/// (from the API or the app) that `S.errorMessage` translates to Vietnamese.
class AppException implements Exception {
  const AppException(this.code, {this.message});

  final String code;

  /// Technical detail (English) for logs; never shown as-is to the user.
  final String? message;

  @override
  String toString() =>
      '$runtimeType($code${message == null ? '' : ': $message'})';
}

/// The server answered with a non-2xx status and an `{error, message}` body.
class ApiException extends AppException {
  const ApiException(
    super.code, {
    required this.statusCode,
    super.message,
    this.retryAfter,
  });

  final int statusCode;

  /// From the `Retry-After` header of a 429 (e.g. `ocr_rate_limited`).
  final Duration? retryAfter;

  bool get isUnauthorized => statusCode == 401;
  bool get isNotFound => statusCode == 404;
}

/// No connection to the server (offline, DNS, connection refused...).
class NetworkException extends AppException {
  const NetworkException({super.message}) : super('network_error');
}

/// The server did not answer within the request timeout.
class RequestTimeoutException extends AppException {
  const RequestTimeoutException() : super('timeout');
}

/// Firebase Authentication error, mapped to an app code (e.g. `invalid_credentials`).
class AuthException extends AppException {
  const AuthException(super.code, {super.message});
}
