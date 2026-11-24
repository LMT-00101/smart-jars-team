// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../app/skins/jars_colors.dart';
import '../../core/money_format.dart';
import '../../core/strings.dart';
import '../../data/models/jar.dart';
import '../../data/models/linked_bank.dart';
import '../../data/models/transfer_request.dart';
import 'bank_logo.dart';
import 'jar_avatar.dart';

/// Balance of [source] (null for a card: the bank holds that money, or for
/// an unknown jar).
int? transferSourceBalance(
  TransferSource source, {
  required int walletBalance,
  required List<Jar> jars,
}) => switch (source) {
  WalletSource() => walletBalance,
  JarSource(:final jarId) =>
    jars.where((j) => j.id == jarId).map((j) => j.balance).firstOrNull,
  CardSource() => null,
};

/// "Từ nguồn" of a transfer: the wallet and the savings jars (with their
/// balance) and the linked cards (without balance). Non-savings jars are not
/// offered: only the wallet and savings jars can send money out.
class TransferSourcePicker extends StatelessWidget {
  const TransferSourcePicker({
    super.key,
    required this.jars,
    required this.banks,
    required this.walletBalance,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  /// All jars of the user; only savings jars are listed.
  final List<Jar> jars;
  final List<LinkedBank> banks;
  final int walletBalance;
  final TransferSource? value;
  final ValueChanged<TransferSource?> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final options = <(TransferSource, _Option)>[
      (
        const WalletSource(),
        _Option(
          leading: const CircleAvatar(
            child: Icon(Icons.account_balance_wallet_outlined),
          ),
          name: S.sourceWallet,
          balance: walletBalance,
        ),
      ),
      for (final jar in jars.where((j) => j.isSavings))
        (
          JarSource(jar.id),
          _Option(
            leading: JarAvatar(icon: jar.icon, color: jar.color),
            name: jar.name,
            caption: S.sourceSavingsJars,
            balance: jar.balance,
          ),
        ),
      for (final bank in banks)
        (
          CardSource(bank.id),
          _Option(
            leading: BankLogo(url: bank.logo, radius: 16),
            name: bank.label,
            caption: S.sourceCards,
          ),
        ),
    ];
    final current = options.any((o) => o.$1 == value) ? value : null;
    return DropdownButtonFormField<TransferSource>(
      key: ValueKey(current),
      initialValue: current,
      isExpanded: true,
      itemHeight: null,
      decoration: const InputDecoration(labelText: S.transferSourceLabel),
      hint: const Text(S.pickSource),
      items: [
        for (final (source, option) in options)
          DropdownMenuItem(value: source, child: option),
      ],
      // The field itself has room for one line: no caption there.
      selectedItemBuilder: (context) => [
        for (final (_, option) in options) option.withoutCaption(),
      ],
      onChanged: enabled ? onChanged : null,
      validator: (v) => v == null ? S.pickSource : null,
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.leading,
    required this.name,
    this.caption,
    this.balance,
  });

  final Widget leading;
  final String name;
  final String? caption;
  final int? balance;

  _Option withoutCaption() =>
      _Option(leading: leading, name: name, balance: balance);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: caption == null
                ? Text(name, overflow: TextOverflow.ellipsis)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(name, overflow: TextOverflow.ellipsis),
                      Text(
                        caption!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: JarsColors.of(context).mutedText,
                        ),
                      ),
                    ],
                  ),
          ),
          if (balance != null) ...[
            const SizedBox(width: 8),
            Text(formatMoney(balance!)),
          ],
        ],
      ),
    );
  }
}
