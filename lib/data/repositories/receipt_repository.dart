import 'dart:convert';
import 'dart:typed_data';

import '../models/money_transaction.dart';
import '../models/receipt.dart';
import '../services/api_client.dart';

/// Receipts of the signed-in user. Scan errors: 422 `receipt_unreadable` /
/// `image_too_large` / `validation_error`, 429 `ocr_rate_limited` (with
/// `retryAfter`), 503 `ocr_unavailable` / `ocr_quota_exceeded`, 504
/// `ocr_timeout`. Save errors: `insufficient_balance`, `jar_not_found`.
abstract class ReceiptRepository {
  /// `POST /receipts/scan` with a JPEG photo; writes nothing.
  Future<ReceiptDraft> scan(Uint8List jpeg);

  /// `POST /receipts`: debits the jar, writes the expense and the receipt.
  Future<({Receipt receipt, MoneyTransaction transaction})> create(
    NewReceipt receipt,
  );

  /// `GET /receipts?month=YYYY-MM&category=` (default: current month).
  Future<ReceiptList> list({String? month, String? category});

  /// `GET /receipts/{id}` with the image (`receipt_not_found`).
  Future<Receipt> get(String id);
}

class ApiReceiptRepository implements ReceiptRepository {
  ApiReceiptRepository(this._api);

  final ApiClient _api;

  @override
  Future<ReceiptDraft> scan(Uint8List jpeg) async {
    final json = await _api.post(
      '/receipts/scan',
      body: {'imageBase64': base64Encode(jpeg), 'mimeType': 'image/jpeg'},
    );
    return ReceiptDraft.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<({Receipt receipt, MoneyTransaction transaction})> create(
    NewReceipt receipt,
  ) async {
    final json = await _api.post(
      '/receipts',
      body: receipt.toMap(),
    ) as Map<String, dynamic>;
    return (
      receipt: Receipt.fromMap(json['receipt'] as Map<String, dynamic>),
      transaction: MoneyTransaction.fromMap(
        json['transaction'] as Map<String, dynamic>,
      ),
    );
  }

  @override
  Future<ReceiptList> list({String? month, String? category}) async {
    final query = Uri(queryParameters: {'month': ?month, 'category': ?category})
        .query;
    final json = await _api.get(
      query.isEmpty ? '/receipts' : '/receipts?$query',
    );
    return ReceiptList.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<Receipt> get(String id) async {
    final json = await _api.get('/receipts/${Uri.encodeComponent(id)}');
    return Receipt.fromMap(json as Map<String, dynamic>);
  }
}
