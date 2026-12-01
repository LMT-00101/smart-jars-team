// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/strings.dart';
import '../../../data/models/stats.dart';

/// Income vs. spending per month. Tapping a month's bars selects that month.
class MonthlyBarChart extends StatelessWidget {
  const MonthlyBarChart({
    super.key,
    required this.stats,
    required this.selected,
    required this.onSelect,
  });

  final MonthlyStats stats;

  /// `YYYY-MM` of the highlighted month.
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final months = stats.months;
    var top = 0;
    for (final m in months) {
      if (m.income > top) top = m.income;
      if (m.expense > top) top = m.expense;
    }
    final maxY = (top == 0 ? 1 : top) * 1.15;

    Color shade(Color c, bool on) => on ? c : c.withValues(alpha: 0.4);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 200,
          child: BarChart(
            key: const ValueKey('stats-monthly-chart'),
            BarChartData(
              maxY: maxY,
              minY: 0,
              alignment: BarChartAlignment.spaceAround,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(),
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (value, meta) {
                      final i = value.toInt();
                      if (i < 0 || i >= months.length) {
                        return const SizedBox.shrink();
                      }
                      final isSel = months[i].month == selected;
                      return SideTitleWidget(
                        meta: meta,
                        child: Text(
                          S.shortMonth(months[i].monthNumber),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: isSel ? null : colors.mutedText,
                            fontWeight: isSel ? FontWeight.bold : null,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                handleBuiltInTouches: false,
                touchCallback: (event, response) {
                  final group = response?.spot?.touchedBarGroupIndex;
                  if (event is FlTapUpEvent && group != null) {
                    onSelect(months[group].month);
                  }
                },
              ),
              barGroups: [
                for (var i = 0; i < months.length; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 4,
                    barRods: [
                      BarChartRodData(
                        toY: months[i].income.toDouble(),
                        width: 12,
                        color: shade(
                          colors.income,
                          months[i].month == selected,
                        ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                      BarChartRodData(
                        toY: months[i].expense.toDouble(),
                        width: 12,
                        color: shade(
                          colors.expense,
                          months[i].month == selected,
                        ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Legend(color: colors.income, label: S.statsIncome),
            const SizedBox(width: 16),
            _Legend(color: colors.expense, label: S.statsExpense),
          ],
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
