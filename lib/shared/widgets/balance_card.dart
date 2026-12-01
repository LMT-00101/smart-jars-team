// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../app/skins/jars_colors.dart';
import '../../core/money_format.dart';
import '../../core/strings.dart';

/// Wallet balance on Home, with an eye icon to hide / show the amount.
class BalanceCard extends StatelessWidget {
  const BalanceCard({
    super.key,
    required this.balance,
    required this.accountNo,
    required this.hidden,
    required this.onToggleHidden,
  });

  final int balance;
  final String accountNo;
  final bool hidden;
  final VoidCallback onToggleHidden;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final jars = JarsColors.of(context);
    final onCard = jars.onBalanceCard;

    return Material(
      color: jars.balanceCardStart,
      elevation: 2,
      shadowColor: Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(jars.radiusLarge),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 8, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    S.walletBalance,
                    style: theme.textTheme.bodyMedium?.copyWith(color: onCard),
                  ),
                ),
                IconButton(
                  onPressed: onToggleHidden,
                  color: onCard,
                  tooltip: hidden ? S.showBalance : S.hideBalance,
                  icon: Icon(
                    hidden
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ],
            ),
            Text(
              hidden ? S.hiddenAmount : formatMoney(balance),
              style: theme.textTheme.headlineMedium?.copyWith(
                color: onCard,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${S.accountNo}: $accountNo',
              style: theme.textTheme.bodyMedium?.copyWith(color: onCard),
            ),
          ],
        ),
      ),
    );
  }
}
