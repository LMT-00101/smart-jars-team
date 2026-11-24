// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/app_info.dart';
import '../../../core/strings.dart';

/// "Thông tin chung": name, version, what the app is, demo limits.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text(S.aboutApp)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 8),
          Icon(Icons.savings, size: 64, color: theme.colorScheme.primary),
          const SizedBox(height: 12),
          Text(
            appName,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
          Text(
            S.versionLabel(appVersion),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.mutedText,
            ),
          ),
          const SizedBox(height: 16),
          Text(S.aboutDescription, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          Text(S.aboutLimitsTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (final line in S.aboutLimits)
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(line),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
