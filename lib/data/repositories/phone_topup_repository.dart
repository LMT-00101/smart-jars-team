import '../models/money_transaction.dart';
import '../models/transfer_endpoint.dart';
import '../services/api_client.dart';

/// Phone top-ups through a simulated carrier. A refusal comes back as a
/// transaction with status `failed` (`failureReason: carrier_rejected`).
/// Errors: `insufficient_balance`, `unsupported_carrier`, `jar_not_found`.
abstract class PhoneTopupRepository {
  /// `POST /phone-topups`.
  Future<MoneyTransaction> topup({
    required String phone,
    required int amount,
    required TransferEndpoint from,
  });
}

class ApiPhoneTopupRepository implements PhoneTopupRepository {
  ApiPhoneTopupRepository(this._api);

  final ApiClient _api;

  @override
  Future<MoneyTransaction> topup({
    required String phone,
    required int amount,
    required TransferEndpoint from,
  }) async {
    final json = await _api.post(
      '/phone-topups',
      body: {'phone': phone, 'amount': amount, 'from': from.toMap()},
    );
    return MoneyTransaction.fromMap(json as Map<String, dynamic>);
  }
}
