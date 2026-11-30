import '../models/money_transaction.dart';
import '../models/transfer_endpoint.dart';
import '../services/api_client.dart';

/// Top-ups and withdrawals through a linked bank (simulated bank: 1–2 s delay,
/// amounts above 50.000.000 đ come back as a transaction with status `failed`).
/// Errors: `insufficient_balance`, `jar_not_savings`, `linked_bank_not_found`,
/// `jar_not_found`.
abstract class BankTransferRepository {
  /// `POST /topups`: linked bank → wallet or a jar.
  Future<MoneyTransaction> topup({
    required String linkedBankId,
    required TransferEndpoint to,
    required int amount,
    String? note,
  });

  /// `POST /withdrawals`: wallet or a savings jar → linked bank.
  Future<MoneyTransaction> withdraw({
    required TransferEndpoint from,
    required String linkedBankId,
    required int amount,
    String? note,
  });
}

class ApiBankTransferRepository implements BankTransferRepository {
  ApiBankTransferRepository(this._api);

  final ApiClient _api;

  @override
  Future<MoneyTransaction> topup({
    required String linkedBankId,
    required TransferEndpoint to,
    required int amount,
    String? note,
  }) async {
    final trimmed = note?.trim() ?? '';
    final json = await _api.post(
      '/topups',
      body: {
        'linkedBankId': linkedBankId,
        'to': to.toMap(),
        'amount': amount,
        if (trimmed.isNotEmpty) 'note': trimmed,
      },
    );
    return MoneyTransaction.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<MoneyTransaction> withdraw({
    required TransferEndpoint from,
    required String linkedBankId,
    required int amount,
    String? note,
  }) async {
    final trimmed = note?.trim() ?? '';
    final json = await _api.post(
      '/withdrawals',
      body: {
        'from': from.toMap(),
        'linkedBankId': linkedBankId,
        'amount': amount,
        if (trimmed.isNotEmpty) 'note': trimmed,
      },
    );
    return MoneyTransaction.fromMap(json as Map<String, dynamic>);
  }
}
