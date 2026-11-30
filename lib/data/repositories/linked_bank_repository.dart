import '../models/bank.dart';
import '../models/linked_bank.dart';
import '../services/api_client.dart';

/// Cards / bank accounts linked to the user. Errors surface as `ApiException`
/// (`bank_already_linked`, `linked_bank_limit`, `linked_bank_not_found`...).
abstract class LinkedBankRepository {
  /// `GET /linked-banks`, oldest first.
  Future<List<LinkedBank>> listLinkedBanks();

  /// `POST /linked-banks`. Only the last 4 digits of [accountNumber] are kept
  /// by the server.
  Future<LinkedBank> linkBank({
    required Bank bank,
    required String accountNumber,
    required String holderName,
  });

  /// `DELETE /linked-banks/{id}`.
  Future<void> unlinkBank(String id);
}

class ApiLinkedBankRepository implements LinkedBankRepository {
  ApiLinkedBankRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<LinkedBank>> listLinkedBanks() async {
    final json = await _api.get('/linked-banks') as List<dynamic>;
    return [
      for (final item in json) LinkedBank.fromMap(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<LinkedBank> linkBank({
    required Bank bank,
    required String accountNumber,
    required String holderName,
  }) async {
    final logo = bank.logo;
    final json = await _api.post(
      '/linked-banks',
      body: {
        'bankBin': bank.bin,
        'bankShortName': bank.shortName,
        if (logo != null && logo.startsWith('https://')) 'logo': logo,
        'accountNumber': accountNumber.replaceAll(RegExp(r'\s'), ''),
        'holderName': holderName.trim(),
      },
    );
    return LinkedBank.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<void> unlinkBank(String id) async {
    await _api.delete('/linked-banks/${Uri.encodeComponent(id)}');
  }
}
