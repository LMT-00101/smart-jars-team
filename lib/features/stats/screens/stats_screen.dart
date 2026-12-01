// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../data/models/stats.dart';
import '../providers.dart';
import '../widgets/monthly_bar_chart.dart';
import '../widgets/spend_by_jar_list.dart';

/// "Thống kê": income vs. spending of the last months (tap a month to select
/// it) and where the selected month's money went.
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  /// `YYYY-MM`; null = the current (last) month.
  String? _selected;

  Future<void> _refresh() async {
    ref.invalidate(spendByJarProvider);
    ref.invalidate(monthlyStatsProvider);
    await ref.read(monthlyStatsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final monthly = ref.watch(monthlyStatsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(S.statsTitle)),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: switch (monthly) {
          AsyncData(:final value) when value.months.isNotEmpty => _content(
            value,
          ),
          AsyncError(:final error) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(32),
            children: [
              Text(S.errorMessage(error), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              Center(
                child: FilledButton(
                  onPressed: () => ref.invalidate(monthlyStatsProvider),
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

  Widget _content(MonthlyStats stats) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final months = stats.months;
    var index = months.indexWhere((m) => m.month == _selected);
    if (index < 0) index = months.length - 1;
    final current = months[index];
    final spend = ref.watch(spendByJarProvider(current.month));

    void select(int i) => setState(() => _selected = months[i].month);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: S.previousMonth,
              onPressed: index > 0 ? () => select(index - 1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                S.monthLabel(current.monthNumber, current.year),
                key: const ValueKey('stats-month'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: S.nextMonth,
              onPressed: index < months.length - 1
                  ? () => select(index + 1)
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _Figure(
                label: S.statsIncome,
                value: current.income,
                color: colors.income,
                valueKey: const ValueKey('stats-income'),
              ),
            ),
            Expanded(
              child: _Figure(
                label: S.statsExpense,
                value: current.expense,
                color: colors.expense,
                valueKey: const ValueKey('stats-expense'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(S.statsMonthlyTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        MonthlyBarChart(
          stats: stats,
          selected: current.month,
          onSelect: (month) => setState(() => _selected = month),
        ),
        const SizedBox(height: 24),
        Text(S.statsByJarTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        switch (spend) {
          AsyncData(:final value) =>
            value.items.every((i) => i.amount <= 0)
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        S.statsEmptyMonth,
                        key: ValueKey('stats-empty'),
                      ),
                    ),
                  )
                : SpendByJarList(data: value),
          AsyncError(:final error) => Column(
            children: [
              Text(S.errorMessage(error), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () =>
                    ref.invalidate(spendByJarProvider(current.month)),
                child: const Text(S.retry),
              ),
            ],
          ),
          _ => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
        },
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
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
