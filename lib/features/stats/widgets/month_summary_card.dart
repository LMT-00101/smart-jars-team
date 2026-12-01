// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../providers.dart';
import 'spend_by_jar_list.dart';

/// Home card under the wallet balance: this month's income, spending, the
/// share of income spent and the biggest spender. Opens "Thống kê". Hidden
/// while loading or when the statistics cannot be loaded (it is a nicety).
class MonthSummaryCard extends ConsumerWidget {
  const MonthSummaryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(monthlyStatsProvider).value;
    final current = stats == null || stats.months.isEmpty
        ? null
        : stats.months.last;
    if (current == null) return const SizedBox.shrink();
    final spend = ref.watch(spendByJarProvider(current.month)).value;
    final top = spend == null || spend.items.isEmpty ? null : spend.items.first;

    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final percent = current.income > 0
        ? (current.expense * 100 / current.income).round()
        : null;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        key: const ValueKey('month-summary'),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(Routes.stats),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        S.homeMonth(current.monthNumber),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    Icon(Icons.chevron_right, color: colors.mutedText),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _Amount(
                        label: S.statsIncome,
                        value: current.income,
                        color: colors.income,
                        valueKey: const ValueKey('month-income'),
                      ),
                    ),
                    Expanded(
                      child: _Amount(
                        label: S.statsExpense,
                        value: current.expense,
                        color: colors.expense,
                        valueKey: const ValueKey('month-expense'),
                      ),
                    ),
                  ],
                ),
                if (percent != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    S.spentOfIncome(percent),
                    key: const ValueKey('month-percent'),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(colors.radiusSmall),
                    child: LinearProgressIndicator(
                      key: const ValueKey('month-percent-bar'),
                      value: (percent / 100).clamp(0.0, 1.0),
                      minHeight: 4,
                      color: percent >= 100 ? colors.danger : colors.expense,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ],
                if (top != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    S.topSpender(spendLabel(top)),
                    key: const ValueKey('month-top'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.mutedText,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({
    required this.label,
    required this.value,
    required this.color,
    required this.valueKey,
  });

  final String label;
  final int value;
  final Color color;
  final Key valueKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: JarsColors.of(context).mutedText,
          ),
        ),
        Text(
          formatMoney(value),
          key: valueKey,
          style: theme.textTheme.titleMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
