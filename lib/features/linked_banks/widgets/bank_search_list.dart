// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/strings.dart';
import '../../../data/models/bank.dart';
import '../../../shared/widgets/bank_logo.dart';
import '../providers.dart';

/// Search field + VietQR bank list (name, code or BIN). Used to link a card
/// and to pick the receiving bank of a transfer.
class BankSearchList extends ConsumerStatefulWidget {
  const BankSearchList({
    super.key,
    required this.onPicked,
    this.autofocus = false,
  });

  final ValueChanged<Bank> onPicked;
  final bool autofocus;

  @override
  ConsumerState<BankSearchList> createState() => _BankSearchListState();
}

class _BankSearchListState extends ConsumerState<BankSearchList> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final banks = ref.watch(banksProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            autofocus: widget.autofocus,
            decoration: const InputDecoration(
              labelText: S.searchBank,
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: banks.when(
            data: (list) {
              final matches = list.where((b) => b.matches(_query)).toList();
              if (matches.isEmpty) {
                return const Center(child: Text(S.noBankFound));
              }
              return ListView.builder(
                itemCount: matches.length,
                itemBuilder: (context, i) {
                  final bank = matches[i];
                  return ListTile(
                    leading: BankLogo(url: bank.logo),
                    title: Text(bank.shortName),
                    subtitle: Text(
                      bank.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => widget.onPicked(bank),
                  );
                },
              );
            },
            error: (error, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(S.bankListFailed),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => ref.invalidate(banksProvider),
                    child: const Text(S.retry),
                  ),
                ],
              ),
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
          ),
        ),
      ],
    );
  }
}

/// Bottom sheet with [BankSearchList]; resolves to the picked bank.
Future<Bank?> showBankPickerSheet(BuildContext context) =>
    showModalBottomSheet<Bank>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: BankSearchList(
          autofocus: true,
          onPicked: (bank) => Navigator.of(context).pop(bank),
        ),
      ),
    );
