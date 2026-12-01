// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

/// One shortcut on Home.
class QuickAction {
  const QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// Grid of round icon buttons with a label underneath.
class QuickActionGrid extends StatelessWidget {
  const QuickActionGrid({
    super.key,
    required this.actions,
    this.columns = 3,
    this.filled = true,
  });

  final List<QuickAction> actions;
  final int columns;

  /// true: primary circle with white icon and a soft shadow; false: tinted
  /// primaryContainer circle.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth / columns;
        return Wrap(
          children: [
            for (final action in actions)
              SizedBox(
                width: width,
                child: _QuickActionButton(action: action, filled: filled),
              ),
          ],
        );
      },
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton({required this.action, required this.filled});

  final QuickAction action;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: action.onTap,
      customBorder: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          children: [
            Material(
              color: filled ? scheme.primary : scheme.primaryContainer,
              elevation: filled ? 2 : 0,
              shadowColor: Colors.black,
              shape: const CircleBorder(),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(
                  action.icon,
                  color: filled ? scheme.onPrimary : scheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              action.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
