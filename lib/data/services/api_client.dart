import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/exceptions.dart';

/// Returns the current Firebase ID token (or null when signed out).
/// With [forceRefresh] the token is refreshed even if not yet expired.
typedef TokenProvider = Future<String?> Function({bool forceRefresh});

/// The only gateway to the backend REST API.
///
/// - Adds `Authorization: Bearer <ID token>` when signed in.
/// - Times out after [timeout] (70 s by default, enough for a Render cold start).
/// - Turns `{error, message}` responses into [ApiException]; network problems
///   into [NetworkException] / [RequestTimeoutException].
/// - On `401 token_expired` or `401 token_revoked` (e.g. right after the
///   password was changed), forces a token refresh (`getIdToken(true)`) and
///   retries exactly once. If the refresh fails (sessions revoked by a
///   password reset elsewhere), throws `token_revoked`; Firebase then signs
///   the user out.
class ApiClient {
  ApiClient({
    required String baseUrl,
    required http.Client httpClient,
    required this.tokenProvider,
    this.timeout = defaultTimeout,
  }) : baseUrl = _trimTrailingSlash(baseUrl),
       _http = httpClient;

  static const Duration defaultTimeout = Duration(seconds: 70);

  /// e.g. `https://smart-jars.onrender.com/api/v1`
  final String baseUrl;
  final Duration timeout;
  final TokenProvider tokenProvider;
  final http.Client _http;

  /// `GET /health` lives at the server root, outside `/api/v1`.
  Uri get healthUri => healthUriFor(baseUrl);

  static Uri healthUriFor(String baseUrl) {
    var root = _trimTrailingSlash(baseUrl);
    const apiPrefix = '/api/v1';
    if (root.endsWith(apiPrefix)) {
      root = root.substring(0, root.length - apiPrefix.length);
    }
    return Uri.parse('$root/health');
  }

  Future<dynamic> get(String path) => _request('GET', path);

  Future<dynamic> post(String path, {Object? body}) =>
      _request('POST', path, body: body);

  Future<dynamic> patch(String path, {Object? body}) =>
      _request('PATCH', path, body: body);

  Future<dynamic> put(String path, {Object? body}) =>
      _request('PUT', path, body: body);

  Future<dynamic> delete(String path) => _request('DELETE', path);

  /// Calls `GET /health` without a token; completes when the server is up.
  Future<void> checkHealth() async {
    _ensureConfigured();
    final response = await _send(http.Request('GET', healthUri));
    _decode(response);
  }

  Future<dynamic> _request(String method, String path, {Object? body}) async {
    _ensureConfigured();
    var response = await _send(await _buildRequest(method, path, body));
    if (response.statusCode == HttpStatus.unauthorized &&
        _retryableAuthCodes.contains(_errorCode(response))) {
      final http.Request retry;
      try {
        retry = await _buildRequest(method, path, body, forceRefresh: true);
      } on AppException {
        rethrow;
      } catch (e) {
        throw ApiException(
          'token_revoked',
          statusCode: HttpStatus.unauthorized,
          message: 'Token refresh failed: $e',
        );
      }
      response = await _send(retry);
    }
    return _decode(response);
  }

  /// 401 codes fixed by a fresh ID token.
  static const _retryableAuthCodes = {'token_expired', 'token_revoked'};

  Future<http.Request> _buildRequest(
    String method,
    String path,
    Object? body, {
    bool forceRefresh = false,
  }) async {
    final request = http.Request(method, Uri.parse('$baseUrl$path'));
    request.headers[HttpHeaders.acceptHeader] = 'application/json';
    final token = await tokenProvider(forceRefresh: forceRefresh);
    if (token != null) {
      request.headers[HttpHeaders.authorizationHeader] = 'Bearer $token';
    }
    if (body != null) {
      request.headers[HttpHeaders.contentTypeHeader] =
          'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    return request;
  }

  Future<http.Response> _send(http.BaseRequest request) async {
    try {
      final streamed = await _http.send(request).timeout(timeout);
      return await http.Response.fromStream(streamed).timeout(timeout);
    } on TimeoutException {
      throw const RequestTimeoutException();
    } on SocketException catch (e) {
      throw NetworkException(message: e.message);
    } on http.ClientException catch (e) {
      throw NetworkException(message: e.message);
    }
  }

  dynamic _decode(http.Response response) {
    final status = response.statusCode;
    if (status >= 200 && status < 300) {
      if (response.bodyBytes.isEmpty) return null;
      return jsonDecode(utf8.decode(response.bodyBytes));
    }
    throw ApiException(
      _errorCode(response) ?? 'http_$status',
      statusCode: status,
      message: _errorMessage(response),
      retryAfter: _retryAfter(response),
    );
  }

  /// `Retry-After` in seconds (the only form the backend sends).
  static Duration? _retryAfter(http.Response response) {
    final seconds = int.tryParse(response.headers['retry-after']?.trim() ?? '');
    return seconds == null || seconds < 0 ? null : Duration(seconds: seconds);
  }

  static Map<String, dynamic>? _errorBody(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  static String? _errorCode(http.Response response) =>
      _errorBody(response)?['error'] as String?;

  static String? _errorMessage(http.Response response) =>
      _errorBody(response)?['message'] as String?;

  void _ensureConfigured() {
    if (baseUrl.isEmpty) {
      throw const AppException(
        'server_not_configured',
        message: 'Run with --dart-define=API_BASE_URL=https://.../api/v1',
      );
    }
  }

  static String _trimTrailingSlash(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;
}
