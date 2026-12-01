// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../core/tx_format.dart';
import '../../../data/models/transaction_history.dart';
import '../../../shared/widgets/transaction_tile.dart';
import '../providers.dart';

/// "Lịch sử giao dịch": this month's total spending vs last month, then all
/// transactions of the month (newest first).
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(S.tabHistory),
        actions: [
          IconButton(
            key: const ValueKey('open-stats'),
            tooltip: S.statsTitle,
            icon: const Icon(Icons.bar_chart),
            onPressed: () => context.push(Routes.stats),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(historyProvider.notifier).refresh(),
        child: switch (history) {
          AsyncData(:final value) => _HistoryList(history: value),
          AsyncError(:final error) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(32),
            children: [
              Text(S.errorMessage(error), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              Center(
                child: FilledButton(
                  onPressed: () => ref.invalidate(historyProvider),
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

class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.history});

  final TransactionHistory history;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _OverviewCard(history: history),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
          child: Text(
            S.recentTransactions,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (history.items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: Text(S.historyEmpty)),
          )
        else
          for (final tx in history.items)
            TransactionTile(
              transaction: tx,
              onTap: () =>
                  context.push(Routes.transactionDetail(tx.id), extra: tx),
            ),
      ],
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.history});

  final TransactionHistory history;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final change = history.changePercent;
    final (String text, Color color, IconData? icon) = switch (change) {
      null => (S.noLastMonthData, colors.mutedText, null),
      0 => (S.sameAsLastMonth, colors.mutedText, Icons.remove),
      // Spending more than last month is bad news.
      > 0 => (formatPercent(change), colors.danger, Icons.arrow_upward),
      _ => (formatPercent(change), colors.success, Icons.arrow_downward),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              S.monthOverview(history.monthNumber),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Text(
              S.totalSpent,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.mutedText,
              ),
            ),
            Text(
              formatMoney(history.totalSpent),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '${S.comparedToLastMonth}: ',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.mutedText,
                  ),
                ),
                if (icon != null)
                  Icon(
                    icon,
                    color: color,
                    size: theme.textTheme.bodyMedium?.fontSize,
                  ),
                Flexible(
                  child: Text(
                    text,
                    style: theme.textTheme.bodyMedium?.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
