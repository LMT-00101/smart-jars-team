// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../app/skins/jars_colors.dart';

/// Temporary content for tabs implemented in later phases.
class PlaceholderView extends StatelessWidget {
  const PlaceholderView({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final jars = JarsColors.of(context);
    final iconSize =
        (Theme.of(context).textTheme.displayMedium?.fontSize ?? 45);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: iconSize, color: jars.mutedText),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: jars.mutedText),
            ),
          ],
        ),
      ),
    );
  }
}
