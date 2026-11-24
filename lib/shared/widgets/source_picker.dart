// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../core/money_format.dart';
import '../../core/strings.dart';
import '../../data/models/jar.dart';
import '../../data/models/transfer_endpoint.dart';
import 'jar_avatar.dart';

/// Balance of [endpoint] among [jars] / the wallet; null if the jar is unknown.
int? endpointBalance(
  TransferEndpoint endpoint, {
  required int walletBalance,
  required List<Jar> jars,
}) => switch (endpoint) {
  WalletEndpoint() => walletBalance,
  JarEndpoint(:final jarId) =>
    jars.where((j) => j.id == jarId).map((j) => j.balance).firstOrNull,
};

/// Dropdown of money sources: the wallet ("Ví", optional) and the jars, each
/// with its balance.
class SourcePicker extends StatelessWidget {
  const SourcePicker({
    super.key,
    required this.label,
    required this.jars,
    required this.walletBalance,
    required this.value,
    required this.onChanged,
    this.includeWallet = true,
    this.hint = S.pickSource,
    this.validator,
  });

  final String label;
  final List<Jar> jars;
  final int walletBalance;
  final TransferEndpoint? value;
  final ValueChanged<TransferEndpoint?> onChanged;
  final bool includeWallet;
  final String hint;
  final FormFieldValidator<TransferEndpoint>? validator;

  @override
  Widget build(BuildContext context) {
    final items = <DropdownMenuItem<TransferEndpoint>>[
      if (includeWallet)
        DropdownMenuItem(
          value: const WalletEndpoint(),
          child: _Option(
            leading: const CircleAvatar(
              child: Icon(Icons.account_balance_wallet_outlined),
            ),
            name: S.wallet,
            balance: walletBalance,
          ),
        ),
      for (final jar in jars)
        DropdownMenuItem(
          value: JarEndpoint(jar.id),
          child: _Option(
            leading: JarAvatar(icon: jar.icon, color: jar.color),
            name: jar.name,
            balance: jar.balance,
          ),
        ),
    ];
    final current = items.any((i) => i.value == value) ? value : null;
    return DropdownButtonFormField<TransferEndpoint>(
      // initialValue is only read once; the key rebuilds the field when the
      // selection is changed from outside (e.g. swapped or reset).
      key: ValueKey(current),
      initialValue: current,
      isExpanded: true,
      itemHeight: null,
      decoration: InputDecoration(labelText: label),
      hint: Text(hint),
      items: items,
      onChanged: onChanged,
      validator: validator,
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.leading,
    required this.name,
    required this.balance,
  });

  final Widget leading;
  final String name;
  final int balance;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(child: Text(name, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          Text(formatMoney(balance)),
        ],
      ),
    );
  }
}
