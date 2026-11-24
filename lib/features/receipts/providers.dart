import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/exceptions.dart';
import '../../data/models/receipt.dart';
import '../../data/providers.dart';
import '../../data/services/receipt_scanner.dart';

/// State of the receipt scan screen.
sealed class ScanState {
  const ScanState();
}

/// Choosing a photo.
class ScanIdle extends ScanState {
  const ScanIdle();
}

/// Waiting for the reader; [offline] when the on-device fallback runs.
class ScanReading extends ScanState {
  const ScanReading(this.photo, {this.offline = false});

  final ReceiptPhoto photo;
  final bool offline;
}

/// Read (or manual entry): go to the review screen.
class ScanDone extends ScanState {
  const ScanDone(this.draft, {this.photo, this.fellBack = false});

  final ReceiptDraft draft;
  final ReceiptPhoto? photo;

  /// The server reader failed and ML Kit read the photo instead.
  final bool fellBack;
}

class ScanFailed extends ScanState {
  const ScanFailed(this.error, {this.photo, this.retryAfter});

  final Object error;
  final ReceiptPhoto? photo;

  /// For 429 `ocr_rate_limited`.
  final Duration? retryAfter;
}

/// Server failures for which the photo is read on the device instead:
/// reader unavailable / out of quota / too slow, or no connection.
const _fallBackCodes = {
  'ocr_unavailable',
  'ocr_quota_exceeded',
  'ocr_timeout',
  'network_error',
  'timeout',
};

bool shouldReadOffline(Object error) =>
    error is AppException &&
    (_fallBackCodes.contains(error.code) ||
        (error is ApiException &&
            (error.statusCode == 503 || error.statusCode == 504)));

/// Reads a photo with Gemini (backend), falling back to ML Kit when the
/// server cannot read it. [cancel] drops a pending result (the request
/// itself cannot be stopped; its answer is ignored).
class ReceiptScanController extends Notifier<ScanState> {
  int _generation = 0;

  @override
  ScanState build() => const ScanIdle();

  Future<void> scan(ReceiptPhoto photo) async {
    final generation = ++_generation;
    bool stale() => generation != _generation;

    state = ScanReading(photo);
    try {
      final draft = await ref.read(remoteReceiptScannerProvider).scan(photo);
      if (!stale()) state = ScanDone(draft, photo: photo);
      return;
    } catch (error) {
      if (stale()) return;
      if (!shouldReadOffline(error)) {
        state = ScanFailed(
          error,
          photo: photo,
          retryAfter: error is ApiException ? error.retryAfter : null,
        );
        return;
      }
      state = ScanReading(photo, offline: true);
      try {
        final draft = await ref.read(offlineReceiptScannerProvider).scan(photo);
        if (!stale()) state = ScanDone(draft, photo: photo, fellBack: true);
      } catch (_) {
        // Report why the server could not read it.
        if (!stale()) state = ScanFailed(error, photo: photo);
      }
    }
  }

  /// "Hủy" while reading: back to choosing a photo.
  void cancel() {
    _generation++;
    state = const ScanIdle();
  }

  /// "Nhập tay": empty draft (keeps the photo to store it).
  void manual([ReceiptPhoto? photo]) {
    _generation++;
    state = ScanDone(const ReceiptDraft.empty(), photo: photo);
  }
}

final receiptScanProvider =
    NotifierProvider.autoDispose<ReceiptScanController, ScanState>(
      ReceiptScanController.new,
    );

/// `YYYY-MM` of [date].
String monthKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}';

/// Month list query: `month` (YYYY-MM) and optional `category`.
typedef ReceiptQuery = ({String month, String? category});

/// `GET /receipts?month=&category=`. Invalidated after saving a receipt.
final receiptsProvider = FutureProvider.autoDispose
    .family<ReceiptList, ReceiptQuery>(
      (ref, q) => ref
          .watch(receiptRepositoryProvider)
          .list(month: q.month, category: q.category),
    );

/// One receipt with its image.
final receiptProvider = FutureProvider.autoDispose.family<Receipt, String>(
  (ref, id) => ref.watch(receiptRepositoryProvider).get(id),
);
