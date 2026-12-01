// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../data/models/plan.dart';
import '../../../shared/widgets/info_row.dart';
import '../../../shared/widgets/primary_button.dart';

/// Shown after "Chia tiền vào hũ": total and what every jar received.
class DistributeResultScreen extends StatelessWidget {
  const DistributeResultScreen({super.key, required this.distribution});

  final Distribution distribution;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(
              Icons.check_circle,
              color: colors.success,
              size: (theme.textTheme.displayMedium?.fontSize ?? 45) * 1.6,
            ),
            const SizedBox(height: 12),
            Text(
              S.distributeDone,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                color: colors.success,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              formatMoney(distribution.amount),
              key: const ValueKey('distribute-result-amount'),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              S.distributeNote,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    for (final item in distribution.items)
                      InfoRow(item.jarName, value: formatMoney(item.amount)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            PrimaryButton(label: S.done, onPressed: () => context.pop()),
          ],
        ),
      ),
    );
  }
}
