// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/strings.dart';
import '../../../data/models/app_notification.dart';
import '../../../shared/widgets/snack.dart';
import '../providers.dart';

/// "Thông báo": newest first, unread ones highlighted, "Đọc tất cả".
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  Future<void> _readAll(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(notificationsProvider.notifier).readAll();
    } catch (e) {
      if (context.mounted) showSnack(context, S.errorMessage(e));
    }
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    AppNotification n,
  ) async {
    final txId = n.txId;
    if (txId != null) context.push(Routes.transactionDetail(txId));
    if (n.read) return;
    try {
      await ref.read(notificationsProvider.notifier).markRead(n.id);
    } catch (_) {
      // The list is reloaded so it shows the server state again.
      await ref.read(notificationsProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);
    final unread = ref.watch(unreadCountProvider);

    Widget body;
    if (notifications.hasValue) {
      final items = notifications.requireValue.items;
      body = RefreshIndicator(
        onRefresh: () => ref.read(notificationsProvider.notifier).refresh(),
        child: items.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text(S.notificationsEmpty)),
                ],
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) => NotificationTile(
                  notification: items[i],
                  onTap: () => _open(context, ref, items[i]),
                ),
              ),
      );
    } else if (notifications.hasError) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              S.errorMessage(notifications.error!),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () =>
                  ref.read(notificationsProvider.notifier).refresh(),
              child: const Text(S.retry),
            ),
          ],
        ),
      );
    } else {
      body = const Center(child: CircularProgressIndicator());
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(S.notificationsTitle),
        actions: [
          TextButton(
            onPressed: unread == 0 ? null : () => _readAll(context, ref),
            child: const Text(S.readAll),
          ),
        ],
      ),
      body: body,
    );
  }
}

/// One notification; unread ones have a tinted background, a dot and bold
/// title.
class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.notification,
    required this.onTap,
  });

  final AppNotification notification;
  final VoidCallback onTap;

  static final DateFormat _time = DateFormat('HH:mm dd/MM/yyyy');

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = JarsColors.of(context);
    return Material(
      color: n.read
          ? scheme.surface
          : scheme.primaryContainer.withValues(alpha: 0.35),
      child: ListTile(
        onTap: onTap,
        leading: n.isBudgetAlert
            ? CircleAvatar(
                backgroundColor:
                    (n.type == 'budgetExceeded'
                            ? colors.danger
                            : colors.warning)
                        .withValues(alpha: 0.18),
                child: Icon(
                  Icons.warning_amber_rounded,
                  color: n.type == 'budgetExceeded'
                      ? colors.danger
                      : colors.warning,
                ),
              )
            : CircleAvatar(
                child: Icon(
                  n.read
                      ? Icons.notifications_none
                      : Icons.notifications_active,
                ),
              ),
        title: Text(
          n.title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: n.read ? FontWeight.normal : FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(n.body),
            if (n.createdAt != null)
              Text(
                _time.format(n.createdAt!.toLocal()),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.mutedText,
                ),
              ),
          ],
        ),
        trailing: n.read
            ? null
            : Badge(
                key: const ValueKey('unread-dot'),
                backgroundColor: scheme.primary,
                smallSize: 10,
              ),
        isThreeLine: n.createdAt != null,
      ),
    );
  }
}
