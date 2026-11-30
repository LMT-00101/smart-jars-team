// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/strings.dart';
import '../../notifications/providers.dart';

/// "Cài đặt thông báo": system notifications on/off (stored on the device).
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(systemNotificationsProvider);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text(S.notificationSettings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: const Text(S.systemNotifications),
              subtitle: const Text(S.systemNotificationsHint),
              value: enabled,
              onChanged: (v) =>
                  ref.read(systemNotificationsProvider.notifier).set(v),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            S.notificationsLimitNote,
            style: theme.textTheme.bodySmall?.copyWith(
              color: JarsColors.of(context).mutedText,
            ),
          ),
        ],
      ),
    );
  }
}
