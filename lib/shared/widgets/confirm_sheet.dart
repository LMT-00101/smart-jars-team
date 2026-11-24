// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../app/skins/jars_colors.dart';
import '../../core/strings.dart';

/// Bottom sheet asking the user to confirm an action. Resolves to true only
/// when the confirm button is pressed.
Future<bool> showConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final theme = Theme.of(context);
      final danger = JarsColors.of(context).danger;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              Text(message, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 24),
              FilledButton(
                style: destructive
                    ? FilledButton.styleFrom(backgroundColor: danger)
                    : null,
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(confirmLabel),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(S.cancel),
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
}
