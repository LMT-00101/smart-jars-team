import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/data/models/receipt.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/receipts/providers.dart';
import 'package:smart_jars/features/receipts/screens/receipt_review_screen.dart';

import '../helpers/mocks.dart';

void main() {
  late FakeReceiptScanner remote;
  late FakeReceiptScanner offline;
  late ProviderContainer container;

  final offlineDraft = ReceiptDraft(
    merchant: 'Circle K',
    total: 45000,
    ocrSource: OcrSource.mlkit,
  );

  setUp(() {
    remote = FakeReceiptScanner(testDraft);
    offline = FakeReceiptScanner(offlineDraft);
    container = ProviderContainer.test(
      overrides: [
        remoteReceiptScannerProvider.overrideWithValue(remote),
        offlineReceiptScannerProvider.overrideWithValue(offline),
      ],
    );
    container.listen(receiptScanProvider, (_, _) {});
  });

  ReceiptScanController controller() =>
      container.read(receiptScanProvider.notifier);
  ScanState state() => container.read(receiptScanProvider);

  test('Gemini reads the photo', () async {
    await controller().scan(testPhoto);
    final s = state() as ScanDone;
    expect(s.draft, testDraft);
    expect(s.fellBack, isFalse);
    expect(s.photo, testPhoto);
    expect(offline.calls, 0);
  });

  for (final error in [
    const ApiException('ocr_unavailable', statusCode: 503),
    const ApiException('ocr_quota_exceeded', statusCode: 503),
    const ApiException('ocr_timeout', statusCode: 504),
    const ApiException('http_502', statusCode: 503),
    const NetworkException(),
    const RequestTimeoutException(),
  ]) {
    test('${error.code}: falls back to ML Kit', () async {
      remote.result = error;
      await controller().scan(testPhoto);
      final s = state() as ScanDone;
      expect(s.fellBack, isTrue);
      expect(s.draft.ocrSource, OcrSource.mlkit);
      expect(offline.calls, 1);
    });
  }

  test('server down and ML Kit fails → Failed with the server error', () async {
    remote.result = const ApiException('ocr_unavailable', statusCode: 503);
    offline.result = const AppException('ocr_offline_failed');
    await controller().scan(testPhoto);
    final s = state() as ScanFailed;
    expect((s.error as AppException).code, 'ocr_unavailable');
    expect(s.photo, testPhoto);
  });

  for (final code in [
    'receipt_unreadable',
    'image_too_large',
    'validation_error',
  ]) {
    test('422 $code: no fallback', () async {
      remote.result = ApiException(code, statusCode: 422);
      await controller().scan(testPhoto);
      expect((state() as ScanFailed).error, isA<ApiException>());
      expect(offline.calls, 0);
    });
  }

  test('429 keeps Retry-After, no fallback', () async {
    remote.result = const ApiException(
      'ocr_rate_limited',
      statusCode: 429,
      retryAfter: Duration(seconds: 4),
    );
    await controller().scan(testPhoto);
    final s = state() as ScanFailed;
    expect(s.retryAfter, const Duration(seconds: 4));
    expect(offline.calls, 0);
  });

  test('shows the reading states (server, then on device)', () async {
    remote.result = const NetworkException();
    final gate = Completer<void>();
    offline.gate = gate;
    final states = <ScanState>[];
    container.listen(receiptScanProvider, (_, next) => states.add(next));

    final pending = controller().scan(testPhoto);
    await Future<void>.delayed(Duration.zero);
    expect(
      state(),
      isA<ScanReading>().having((s) => s.offline, 'offline', true),
    );
    gate.complete();
    await pending;
    expect(
      states.first,
      isA<ScanReading>().having((s) => s.offline, 'offline', false),
    );
    expect(state(), isA<ScanDone>());
  });

  test('"Hủy" while reading drops the late result', () async {
    final gate = Completer<void>();
    remote.gate = gate;
    final pending = controller().scan(testPhoto);
    expect(state(), isA<ScanReading>());

    controller().cancel();
    expect(state(), isA<ScanIdle>());
    gate.complete();
    await pending;
    expect(state(), isA<ScanIdle>());
  });

  test('"Nhập tay" gives an empty manual draft', () {
    controller().manual(testPhoto);
    final s = state() as ScanDone;
    expect(s.draft.ocrSource, OcrSource.manual);
    expect(s.draft.merchant, isNull);
    expect(s.photo, testPhoto);
  });

  test('initialReceiptDate: missing, future or too old → today', () {
    final now = DateTime(2026, 11, 22, 15);
    final today = DateTime(2026, 11, 22);
    expect(initialReceiptDate(null, now), today);
    expect(initialReceiptDate(DateTime(2026, 11, 23), now), today);
    expect(initialReceiptDate(DateTime(2024, 1, 1), now), today);
    expect(
      initialReceiptDate(DateTime(2026, 10, 2), now),
      DateTime(2026, 10, 2),
    );
  });

  test('monthKey', () {
    expect(monthKey(DateTime(2026, 3, 9)), '2026-03');
  });
}
