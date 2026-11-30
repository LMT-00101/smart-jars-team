import '../models/money_transaction.dart';
import '../services/api_client.dart';

abstract class ExpenseRepository {
  /// `POST /expenses`: spends [amount] from a jar. [category] is an English
  /// code (see `expenseCategories`). Without [spentAt] the server uses "now".
  Future<MoneyTransaction> recordExpense({
    required String jarId,
    required int amount,
    required String category,
    String? note,
    DateTime? spentAt,
  });
}

class ApiExpenseRepository implements ExpenseRepository {
  ApiExpenseRepository(this._api);

  final ApiClient _api;

  @override
  Future<MoneyTransaction> recordExpense({
    required String jarId,
    required int amount,
    required String category,
    String? note,
    DateTime? spentAt,
  }) async {
    final trimmed = note?.trim() ?? '';
    final json = await _api.post(
      '/expenses',
      body: {
        'jarId': jarId,
        'amount': amount,
        'category': category,
        if (trimmed.isNotEmpty) 'note': trimmed,
        if (spentAt != null) 'spentAt': spentAt.toUtc().toIso8601String(),
      },
    );
    return MoneyTransaction.fromMap(json as Map<String, dynamic>);
  }
}
