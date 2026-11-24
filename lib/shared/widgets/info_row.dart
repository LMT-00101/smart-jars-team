// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../app/skins/jars_colors.dart';

/// "Label ........ value" row used in result and detail screens.
/// Give [child] instead of [value] to show a widget (e.g. a [StatusTag]).
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, {super.key, this.value, this.child})
    : assert(value != null || child != null);

  final String label;
  final String? value;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: JarsColors.of(context).mutedText,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              child:
                  child ??
                  Text(
                    value!,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodyMedium,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
