// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/strings.dart';
import '../../../data/models/linked_bank.dart';
import '../../../shared/widgets/bank_logo.dart';
import '../../../shared/widgets/confirm_sheet.dart';
import '../../../shared/widgets/snack.dart';
import '../providers.dart';

/// "Thanh toán và liên kết": the user's linked cards / accounts.
class LinkedBanksScreen extends ConsumerWidget {
  const LinkedBanksScreen({super.key});

  Future<void> _unlink(
    BuildContext context,
    WidgetRef ref,
    LinkedBank bank,
  ) async {
    final ok = await showConfirmSheet(
      context,
      title: S.unlinkBank,
      message: S.unlinkBankConfirm(bank.label),
      confirmLabel: S.unlinkBank,
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(linkedBanksProvider.notifier).unlink(bank.id);
      if (context.mounted) showSnack(context, S.bankUnlinked);
    } catch (e) {
      if (context.mounted) showSnack(context, S.errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final banks = ref.watch(linkedBanksProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(S.linkedBanksTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(Routes.linkBank),
        icon: const Icon(Icons.add_card),
        label: const Text(S.linkBank),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(linkedBanksProvider.notifier).refresh(),
        child: switch (banks) {
          AsyncData(:final value) when value.isEmpty => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(32),
            children: const [Center(child: Text(S.linkedBanksEmpty))],
          ),
          AsyncData(:final value) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
            children: [
              for (final bank in value)
                Card(
                  child: ListTile(
                    leading: BankLogo(url: bank.logo),
                    title: Text(bank.label),
                    subtitle: Text(bank.holderName),
                    trailing: IconButton(
                      tooltip: S.unlinkBank,
                      icon: const Icon(Icons.link_off),
                      onPressed: () => _unlink(context, ref, bank),
                    ),
                  ),
                ),
            ],
          ),
          AsyncError(:final error) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(32),
            children: [
              Text(S.errorMessage(error), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              Center(
                child: FilledButton(
                  onPressed: () => ref.invalidate(linkedBanksProvider),
                  child: const Text(S.retry),
                ),
              ),
            ],
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}
