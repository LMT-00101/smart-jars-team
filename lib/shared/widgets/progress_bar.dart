// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../app/skins/jars_colors.dart';
import '../../data/models/plan.dart';

/// Colour of a plan status from the active skin: ok green, warning amber,
/// exceeded red; [PlanStatus.none] (savings jars) is neutral.
Color planStatusColor(BuildContext context, PlanStatus status) {
  final colors = JarsColors.of(context);
  return switch (status) {
    PlanStatus.exceeded => colors.danger,
    PlanStatus.warning => colors.warning,
    PlanStatus.ok => colors.success,
    PlanStatus.none => Theme.of(context).colorScheme.primary,
  };
}

/// Progress of [percent] (0–100+, clamped to a full bar) coloured by [status].
class PlanProgressBar extends StatelessWidget {
  const PlanProgressBar({
    super.key,
    required this.percent,
    required this.status,
    this.height = 4,
  });

  final double percent;
  final PlanStatus status;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = JarsColors.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(colors.radiusSmall),
      child: LinearProgressIndicator(
        value: (percent / 100).clamp(0.0, 1.0),
        minHeight: height,
        color: planStatusColor(context, status),
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
    );
  }
}
