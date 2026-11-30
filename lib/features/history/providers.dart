import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/money_transaction.dart';
import '../../data/models/transaction_history.dart';
import '../../data/providers.dart';

/// Transactions of the current month with the spending summary. Reloaded when
/// the History tab is opened, on pull-to-refresh and after money operations.
class HistoryController extends AsyncNotifier<TransactionHistory> {
  @override
  Future<TransactionHistory> build() =>
      ref.watch(transactionRepositoryProvider).history();

  /// Reloads, keeping the current data on screen while loading.
  Future<void> refresh() async {
    state = await AsyncValue.guard(
      () => ref.read(transactionRepositoryProvider).history(),
    );
  }
}

final historyProvider =
    AsyncNotifierProvider<HistoryController, TransactionHistory>(
      HistoryController.new,
    );

/// One transaction by id (`GET /transactions/{id}`).
final transactionProvider = FutureProvider.autoDispose
    .family<MoneyTransaction, String>(
      (ref, id) => ref.watch(transactionRepositoryProvider).getTransaction(id),
    );
