// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/strings.dart';

/// Common layout of the login and register screens.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.children,
    this.errorText,
  });

  final String title;
  final List<Widget> children;

  /// Error from the last submit, shown above the form fields.
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final jars = JarsColors.of(context);
    final logoSize = (theme.textTheme.displaySmall?.fontSize ?? 36) * 1.5;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.savings_rounded,
                  size: logoSize,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 8),
                Text(
                  S.appName,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: jars.mutedText,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 24),
                if (errorText != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: jars.danger.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(jars.radiusSmall),
                    ),
                    child: Text(
                      errorText!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: jars.danger,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
