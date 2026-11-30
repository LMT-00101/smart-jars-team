import '../models/money_transaction.dart';
import '../models/transfer_request.dart';
import '../services/api_client.dart';

/// Sending money to another Smart Jars user or a bank account. When a bank is
/// involved (card source or bank target) amounts above 50.000.000 đ come back
/// as a transaction with status `failed`. Errors: `insufficient_balance`,
/// `jar_not_savings`, `self_transfer`, `account_not_found`, `jar_not_found`,
/// `linked_bank_not_found`.
abstract class TransferRepository {
  /// `POST /transfers`; returns the sender's transaction.
  Future<MoneyTransaction> transfer({
    required TransferSource from,
    required TransferTarget to,
    required int amount,
    String? note,
  });
}

class ApiTransferRepository implements TransferRepository {
  ApiTransferRepository(this._api);

  final ApiClient _api;

  @override
  Future<MoneyTransaction> transfer({
    required TransferSource from,
    required TransferTarget to,
    required int amount,
    String? note,
  }) async {
    final trimmed = note?.trim() ?? '';
    final json = await _api.post(
      '/transfers',
      body: {
        'from': from.toMap(),
        'to': to.toMap(),
        'amount': amount,
        if (trimmed.isNotEmpty) 'note': trimmed,
      },
    );
    return MoneyTransaction.fromMap(json as Map<String, dynamic>);
  }
}
