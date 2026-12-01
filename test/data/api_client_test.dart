import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/data/services/api_client.dart';

import '../helpers/mocks.dart';

void main() {
  late MockHttpClient http_;
  late List<bool> tokenRequests;

  setUpAll(() => registerFallbackValue(FakeBaseRequest()));

  setUp(() {
    http_ = MockHttpClient();
    tokenRequests = [];
  });

  ApiClient client({
    String baseUrl = 'https://api.test/api/v1',
    String? token = 'tok-1',
    Duration timeout = ApiClient.defaultTimeout,
  }) => ApiClient(
    baseUrl: baseUrl,
    httpClient: http_,
    timeout: timeout,
    tokenProvider: ({bool forceRefresh = false}) async {
      tokenRequests.add(forceRefresh);
      return forceRefresh ? 'tok-2' : token;
    },
  );

  http.Request captured() =>
      verify(() => http_.send(captureAny())).captured.last as http.Request;

  test('PUT sends a JSON body with the token', () async {
    when(() => http_.send(any()))
        .thenAnswer((_) async => jsonResponse(200, {'income': 1000000}));

    final result = await client().put('/plan', body: {'income': 1000000});

    expect(result, {'income': 1000000});
    final req = captured();
    expect(req.method, 'PUT');
    expect(req.url.toString(), 'https://api.test/api/v1/plan');
    expect(req.body, '{"income":1000000}');
    expect(req.headers[HttpHeaders.authorizationHeader], 'Bearer tok-1');
  });

  test('default timeout is 70 seconds', () {
    expect(ApiClient.defaultTimeout, const Duration(seconds: 70));
  });

  test('GET builds the URL and sends the bearer token', () async {
    when(() => http_.send(any()))
        .thenAnswer((_) async => jsonResponse(200, {'ok': true}));

    final result = await client().get('/users/me');

    expect(result, {'ok': true});
    final req = captured();
    expect(req.method, 'GET');
    expect(req.url.toString(), 'https://api.test/api/v1/users/me');
    expect(req.headers[HttpHeaders.authorizationHeader], 'Bearer tok-1');
    expect(req.headers[HttpHeaders.acceptHeader], 'application/json');
  });

  test(
    'POST sends a JSON body; trailing slash in base URL is ignored',
    () async {
      when(() => http_.send(any()))
          .thenAnswer((_) async => jsonResponse(201, {'uid': 'u'}));

      await client(baseUrl: 'https://api.test/api/v1/')
          .post('/users', body: {'displayName': 'Á', 'phone': '0912345678'});

      final req = captured();
      expect(req.method, 'POST');
      expect(req.url.toString(), 'https://api.test/api/v1/users');
      expect(
        req.headers[HttpHeaders.contentTypeHeader],
        startsWith('application/json'),
      );
      expect(req.body, '{"displayName":"Á","phone":"0912345678"}');
    },
  );

  test('no Authorization header when signed out', () async {
    when(() => http_.send(any()))
        .thenAnswer((_) async => jsonResponse(200, {}));

    await client(token: null).get('/x');

    expect(
      captured().headers.containsKey(HttpHeaders.authorizationHeader),
      isFalse,
    );
  });

  test('empty 2xx body returns null', () async {
    when(() => http_.send(any()))
        .thenAnswer((_) async => jsonResponse(204, null));
    expect(await client().delete('/jars/1'), isNull);
  });

  test('error body becomes ApiException with code and status', () async {
    when(() => http_.send(any())).thenAnswer(
      (_) async => jsonResponse(409, {
        'error': 'phone_taken',
        'message': 'This phone number is already registered',
      }),
    );

    await expectLater(
      client().post('/users', body: {}),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', 'phone_taken')
            .having((e) => e.statusCode, 'statusCode', 409),
      ),
    );
  });

  test('non-JSON error body falls back to http_<status>', () async {
    when(() => http_.send(any())).thenAnswer(
      (_) async => http.StreamedResponse(Stream.value('<html>'.codeUnits), 502),
    );

    await expectLater(
      client().get('/x'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'http_502')),
    );
  });

  test('401 token_expired refreshes the token and retries once', () async {
    final responses = [
      jsonResponse(401, {'error': 'token_expired', 'message': 'expired'}),
      jsonResponse(200, {'ok': 1}),
    ];
    when(() => http_.send(any()))
        .thenAnswer((_) async => responses.removeAt(0));

    final result = await client().get('/users/me');

    expect(result, {'ok': 1});
    expect(tokenRequests, [false, true]);
    final requests = verify(() => http_.send(captureAny())).captured;
    expect(requests, hasLength(2));
    expect(
      (requests.last as http.Request).headers[HttpHeaders.authorizationHeader],
      'Bearer tok-2',
    );
  });

  test('401 token_revoked forces a refresh and retries exactly once', () async {
    final responses = [
      jsonResponse(401, {'error': 'token_revoked', 'message': 'revoked'}),
      jsonResponse(200, {'ok': 2}),
    ];
    when(() => http_.send(any()))
        .thenAnswer((_) async => responses.removeAt(0));

    expect(await client().post('/receipts', body: {'a': 1}), {'ok': 2});
    expect(tokenRequests, [false, true]);
    final requests = verify(() => http_.send(captureAny())).captured;
    expect(requests, hasLength(2));
    final retry = requests.last as http.Request;
    expect(retry.headers[HttpHeaders.authorizationHeader], 'Bearer tok-2');
    expect(retry.body, '{"a":1}');
  });

  test('still revoked after the refresh: no second retry', () async {
    when(() => http_.send(any())).thenAnswer(
      (_) async => jsonResponse(401, {'error': 'token_revoked', 'message': ''}),
    );
    await expectLater(
      client().get('/users/me'),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'token_revoked'),
      ),
    );
    verify(() => http_.send(any())).called(2);
    expect(tokenRequests, [false, true]);
  });

  test('refresh refused (sessions revoked) → token_revoked', () async {
    when(() => http_.send(any())).thenAnswer(
      (_) async => jsonResponse(401, {'error': 'token_revoked', 'message': ''}),
    );
    final api = ApiClient(
      baseUrl: 'https://api.test/api/v1',
      httpClient: http_,
      tokenProvider: ({bool forceRefresh = false}) async {
        if (forceRefresh) throw StateError('user-token-expired');
        return 'tok-1';
      },
    );
    await expectLater(
      api.get('/users/me'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', 'token_revoked')
            .having((e) => e.statusCode, 'status', 401),
      ),
    );
    verify(() => http_.send(any())).called(1);
  });

  test('other 401 errors are not retried', () async {
    when(() => http_.send(any())).thenAnswer(
      (_) async => jsonResponse(401, {'error': 'invalid_token', 'message': ''}),
    );

    await expectLater(
      client().get('/users/me'),
      throwsA(isA<ApiException>().having((e) => e.isUnauthorized, '401', true)),
    );
    verify(() => http_.send(any())).called(1);
  });

  test('timeout becomes RequestTimeoutException', () async {
    when(() => http_.send(any()))
        .thenAnswer((_) => Completer<http.StreamedResponse>().future);

    await expectLater(
      client(timeout: const Duration(milliseconds: 20)).get('/x'),
      throwsA(isA<RequestTimeoutException>()),
    );
  });

  test('connection errors become NetworkException', () async {
    when(() => http_.send(any()))
        .thenThrow(http.ClientException('Failed host lookup'));
    await expectLater(client().get('/x'), throwsA(isA<NetworkException>()));

    when(() => http_.send(any())).thenThrow(const SocketException('refused'));
    await expectLater(client().get('/x'), throwsA(isA<NetworkException>()));
  });

  test('missing base URL fails with server_not_configured', () async {
    await expectLater(
      client(baseUrl: '').get('/x'),
      throwsA(
        isA<AppException>().having(
          (e) => e.code,
          'code',
          'server_not_configured',
        ),
      ),
    );
    verifyNever(() => http_.send(any()));
  });

  group('health', () {
    test('health URL is at the server root', () {
      expect(
        ApiClient.healthUriFor('https://x.onrender.com/api/v1').toString(),
        'https://x.onrender.com/health',
      );
      expect(
        ApiClient.healthUriFor('https://x.onrender.com/api/v1/').toString(),
        'https://x.onrender.com/health',
      );
      expect(
        ApiClient.healthUriFor('http://10.0.2.2:3000').toString(),
        'http://10.0.2.2:3000/health',
      );
    });

    test('checkHealth calls /health without a token', () async {
      when(() => http_.send(any()))
          .thenAnswer((_) async => jsonResponse(200, {'status': 'ok'}));

      await client().checkHealth();

      final req = captured();
      expect(req.url.toString(), 'https://api.test/health');
      expect(req.headers.containsKey(HttpHeaders.authorizationHeader), isFalse);
      expect(tokenRequests, isEmpty);
    });

    test('checkHealth throws when the server is unhealthy', () async {
      when(() => http_.send(any()))
          .thenAnswer((_) async => jsonResponse(503, {}));
      await expectLater(client().checkHealth(), throwsA(isA<ApiException>()));
    });
  });
}
