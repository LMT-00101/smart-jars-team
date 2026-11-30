import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/bank.dart';
import '../../data/models/linked_bank.dart';
import '../../data/providers.dart';

/// Vietnamese banks from VietQR (cache / network / bundled fallback).
final banksProvider = FutureProvider<List<Bank>>(
  (ref) => ref.watch(bankApiServiceProvider).banks(),
);

/// The user's linked cards / accounts (`GET /linked-banks`); reloaded after
/// linking or unlinking. Mutations throw `AppException` for the UI.
class LinkedBanksController extends AsyncNotifier<List<LinkedBank>> {
  @override
  Future<List<LinkedBank>> build() =>
      ref.watch(linkedBankRepositoryProvider).listLinkedBanks();

  Future<void> refresh() async {
    state = await AsyncValue.guard(
      () => ref.read(linkedBankRepositoryProvider).listLinkedBanks(),
    );
  }

  Future<LinkedBank> link({
    required Bank bank,
    required String accountNumber,
    required String holderName,
  }) async {
    final linked = await ref
        .read(linkedBankRepositoryProvider)
        .linkBank(
          bank: bank,
          accountNumber: accountNumber,
          holderName: holderName,
        );
    await refresh();
    return linked;
  }

  Future<void> unlink(String id) async {
    await ref.read(linkedBankRepositoryProvider).unlinkBank(id);
    await refresh();
  }
}

final linkedBanksProvider =
    AsyncNotifierProvider<LinkedBanksController, List<LinkedBank>>(
      LinkedBanksController.new,
    );
