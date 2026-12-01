// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../app/skins/jars_colors.dart';
import '../../core/strings.dart';

/// Small rounded tag for a transaction status: Thành công / Thất bại /
/// Đã yêu cầu hoàn/hủy.
class StatusTag extends StatelessWidget {
  const StatusTag({super.key, required this.status});

  /// success | failed | refundRequested
  final String status;

  @override
  Widget build(BuildContext context) {
    final colors = JarsColors.of(context);
    final color = switch (status) {
      'success' => colors.success,
      'failed' => colors.danger,
      _ => colors.warning,
    };
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: color.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(colors.radiusSmall),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Text(
          S.txStatus(status),
          style: theme.textTheme.labelSmall?.copyWith(color: color),
        ),
      ),
    );
  }
}
