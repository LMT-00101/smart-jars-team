// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/strings.dart';
import '../../../data/models/jar.dart';
import '../../../shared/widgets/jar_avatar.dart';

/// Share of money in each jar (jars with a positive balance), with a legend.
class JarsPieChart extends StatelessWidget {
  const JarsPieChart({super.key, required this.jars});

  final List<Jar> jars;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = JarsColors.of(context).mutedText;
    final filled = jars.where((j) => j.balance > 0).toList();
    final total = filled.fold<int>(0, (sum, j) => sum + j.balance);

    if (total == 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          S.jarsChartEmpty,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: muted),
        ),
      );
    }

    String percent(Jar j) => '${(j.balance * 100 / total).toStringAsFixed(1)}%';

    return Column(
      children: [
        SizedBox(
          height: 180,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 40,
              sections: [
                for (final jar in filled)
                  PieChartSectionData(
                    value: jar.balance.toDouble(),
                    color: jarColor(jar.color),
                    radius: 50,
                    showTitle: false,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            for (final jar in filled)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 12, color: jarColor(jar.color)),
                  const SizedBox(width: 4),
                  Text(
                    '${jar.name} ${percent(jar)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
