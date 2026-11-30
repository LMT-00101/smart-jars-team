import '../models/money_transaction.dart';
import '../models/transaction_history.dart';
import '../services/api_client.dart';

/// Transaction history of the signed-in user.
abstract class TransactionRepository {
  /// `GET /transactions?month=YYYY-MM`; without [month] the server uses the
  /// current month (Vietnam time).
  Future<TransactionHistory> history({String? month});

  /// `GET /transactions/{id}` (`transaction_not_found` when missing).
  Future<MoneyTransaction> getTransaction(String id);

  /// `GET /transactions/search?q=&limit=` over the whole history (title, note,
  /// code, counterparty, amount; ignores case and diacritics). Newest first.
  Future<List<MoneyTransaction>> search(String query, {int limit = 50});

  /// `POST /transactions/{id}/refund-request` ("Yêu cầu hoàn/hủy"); returns
  /// the updated transaction. Errors: `not_refundable`,
  /// `refund_window_expired`, `refund_already_requested`.
  Future<MoneyTransaction> requestRefund(String id, {String? reason});
}

class ApiTransactionRepository implements TransactionRepository {
  ApiTransactionRepository(this._api);

  final ApiClient _api;

  @override
  Future<TransactionHistory> history({String? month}) async {
    final query = month == null
        ? ''
        : '?month=${Uri.encodeQueryComponent(month)}';
    final json = await _api.get('/transactions$query');
    return TransactionHistory.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<MoneyTransaction> getTransaction(String id) async {
    final json = await _api.get('/transactions/${Uri.encodeComponent(id)}');
    return MoneyTransaction.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<MoneyTransaction> requestRefund(String id, {String? reason}) async {
    final trimmed = reason?.trim() ?? '';
    final json = await _api.post(
      '/transactions/${Uri.encodeComponent(id)}/refund-request',
      body: {if (trimmed.isNotEmpty) 'reason': trimmed},
    );
    return MoneyTransaction.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<List<MoneyTransaction>> search(String query, {int limit = 50}) async {
    final q = Uri.encodeQueryComponent(query.trim());
    final json = await _api.get(
      '/transactions/search?q=$q&limit=$limit',
    ) as Map<String, dynamic>;
    return [
      for (final item in json['items'] as List<dynamic>? ?? const [])
        MoneyTransaction.fromMap(item as Map<String, dynamic>),
    ];
  }
}
