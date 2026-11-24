// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../data/models/linked_bank.dart';
import 'bank_logo.dart';

/// Dropdown of the user's linked cards / accounts (no balance shown).
/// With no linked bank it shows a button to link one instead.
class LinkedBankPicker extends StatelessWidget {
  const LinkedBankPicker({
    super.key,
    required this.label,
    required this.banks,
    required this.value,
    required this.onChanged,
    required this.onLinkNew,
    this.enabled = true,
  });

  final String label;
  final List<LinkedBank> banks;

  /// Id of the selected linked bank.
  final String? value;
  final ValueChanged<String?> onChanged;
  final VoidCallback onLinkNew;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (banks.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: enabled ? onLinkNew : null,
            icon: const Icon(Icons.add_card),
            label: const Text(S.linkBank),
          ),
        ],
      );
    }
    final current = banks.any((b) => b.id == value) ? value : null;
    return DropdownButtonFormField<String>(
      key: ValueKey(current),
      initialValue: current,
      isExpanded: true,
      itemHeight: null,
      decoration: InputDecoration(labelText: label),
      hint: const Text(S.pickLinkedBank),
      items: [
        for (final bank in banks)
          DropdownMenuItem(
            value: bank.id,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  BankLogo(url: bank.logo, radius: 16),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(bank.label, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
          ),
      ],
      onChanged: enabled ? onChanged : null,
      validator: (v) => v == null ? S.pickLinkedBank : null,
    );
  }
}
