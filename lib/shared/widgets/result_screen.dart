// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/skins/jars_colors.dart';
import '../../core/money_format.dart';
import '../../core/strings.dart';
import '../../data/models/money_transaction.dart';
import 'info_row.dart';
import 'primary_button.dart';

/// Shown after a money operation: status, amount and the transaction details.
class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.transaction});

  final MoneyTransaction transaction;

  static final DateFormat _time = DateFormat('HH:mm, dd/MM/yyyy');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final tx = transaction;
    final ok = tx.isSuccess;
    final statusColor = ok ? colors.success : colors.danger;

    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(
              ok ? Icons.check_circle : Icons.cancel,
              color: statusColor,
              size: (theme.textTheme.displayMedium?.fontSize ?? 45) * 1.6,
            ),
            const SizedBox(height: 12),
            Text(
              ok ? S.resultSuccess : S.resultFailed,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(color: statusColor),
            ),
            const SizedBox(height: 8),
            Text(
              formatMoney(tx.amount),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tx.title,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    InfoRow(S.txCode, value: tx.code),
                    if (tx.createdAt != null)
                      InfoRow(
                        S.txTime,
                        value: _time.format(tx.createdAt!.toLocal()),
                      ),
                    InfoRow(S.txSource, value: tx.source.label),
                    InfoRow(S.txTarget, value: tx.target.label),
                    if (tx.category != null)
                      InfoRow(
                        S.expenseCategoryLabel,
                        value: S.expenseCategory(tx.category!),
                      ),
                    if (tx.note != null) InfoRow(S.note, value: tx.note),
                    if (tx.failureReason != null)
                      InfoRow(
                        S.txReason,
                        value: S.failureReason(tx.failureReason!),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: S.done,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
