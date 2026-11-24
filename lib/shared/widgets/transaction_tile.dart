// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/skins/jars_colors.dart';
import '../../core/tx_format.dart';
import '../../data/models/money_transaction.dart';
import 'status_tag.dart';

/// Icon for a transaction type.
IconData transactionIcon(String type) => switch (type) {
  'topup' => Icons.south_west,
  'withdraw' => Icons.north_east,
  'jarTransfer' => Icons.compare_arrows,
  'expense' => Icons.shopping_bag_outlined,
  'p2pOut' => Icons.call_made,
  'p2pIn' => Icons.call_received,
  'bankTransfer' => Icons.account_balance_outlined,
  'phoneTopup' => Icons.phone_android,
  _ => Icons.receipt_long_outlined,
};

/// One row of the history: icon, title, time, signed amount and the status
/// tag when the transaction did not succeed.
class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.transaction, this.onTap});

  final MoneyTransaction transaction;
  final VoidCallback? onTap;

  static final DateFormat _time = DateFormat('HH:mm dd/MM');

  @override
  Widget build(BuildContext context) {
    final tx = transaction;
    final colors = JarsColors.of(context);
    final theme = Theme.of(context);
    final amountColor = !tx.isSuccess
        ? colors.mutedText
        : switch (tx.direction) {
            'in' => colors.income,
            'out' => colors.expense,
            _ => theme.colorScheme.onSurface,
          };
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(child: Icon(transactionIcon(tx.type))),
      title: Text(tx.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: tx.createdAt == null
          ? null
          : Text(_time.format(tx.createdAt!.toLocal())),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            signedMoney(tx.amount, tx.direction),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: amountColor,
              fontWeight: FontWeight.w600,
              decoration: tx.isFailed ? TextDecoration.lineThrough : null,
            ),
          ),
          if (!tx.isSuccess) StatusTag(status: tx.status),
        ],
      ),
    );
  }
}
