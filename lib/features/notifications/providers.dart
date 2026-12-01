import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/app_notification.dart';
import '../../data/providers.dart';
import '../auth/providers.dart';
import '../plan/providers.dart';
import '../stats/providers.dart';
import '../history/providers.dart';
import '../jars/providers.dart';

/// Notifications of the user (newest first) with the unread count. Kept up to
/// date by [NotificationPoller] while the app is open (no realtime / push).
class NotificationsController extends AsyncNotifier<NotificationList> {
  @override
  Future<NotificationList> build() =>
      ref.watch(notificationRepositoryProvider).list();

  Future<void> refresh() async {
    state = await AsyncValue.guard(
      () => ref.read(notificationRepositoryProvider).list(),
    );
  }

  /// Replaces the list with one loaded elsewhere (polling).
  void set(NotificationList list) => state = AsyncData(list);

  /// Marks [id] read: updated on screen first, then on the server.
  Future<void> markRead(String id) async {
    final current = state.value;
    if (current != null) state = AsyncData(current.markRead(id));
    await ref.read(notificationRepositoryProvider).markRead(id);
  }

  Future<void> readAll() async {
    await ref.read(notificationRepositoryProvider).readAll();
    state = AsyncData((state.value ?? NotificationList.empty).markAllRead());
  }
}

final notificationsProvider =
    AsyncNotifierProvider<NotificationsController, NotificationList>(
      NotificationsController.new,
    );

/// Badge on the bell (0 while loading or on error).
final unreadCountProvider = Provider<int>(
  (ref) => ref.watch(notificationsProvider).value?.unreadCount ?? 0,
);

/// Unread notifications of [items] not in [seen]. With [seen] null (first
/// load) nothing is new: notifications that existed before the app was
/// opened are not announced again.
List<AppNotification> newUnread(
  Set<String>? seen,
  List<AppNotification> items,
) {
  if (seen == null) return const [];
  return [
    for (final n in items)
      if (!n.read && !seen.contains(n.id)) n,
  ];
}

/// Polls `GET /notifications` every [interval] while started (the app is in
/// the foreground and signed in). New unread notifications are shown as system
/// notifications and balances are reloaded (money may have come in).
class NotificationPoller {
  NotificationPoller(this._ref, {this.interval = const Duration(seconds: 15)});

  final Ref _ref;
  final Duration interval;

  Timer? _timer;
  Set<String>? _seen;
  bool _polling = false;

  bool get isRunning => _timer != null;

  /// Polls now, then every [interval]. No-op when already running.
  void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(interval, (_) => pollNow());
    unawaited(pollNow());
  }

  /// Pauses polling (app in the background). Already seen ids are kept.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// One poll. Errors (offline, server asleep...) are ignored: the next poll
  /// tries again.
  Future<void> pollNow() async {
    if (_polling) return;
    _polling = true;
    try {
      final list = await _ref.read(notificationRepositoryProvider).list();
      // Only refresh a list someone shows (reading the notifier of a provider
      // that does not exist yet would build it and call the API again).
      if (_ref.read(notificationsProvider.exists)) {
        _ref.read(notificationsProvider.notifier).set(list);
      }
      final fresh = newUnread(_seen, list.items);
      _seen = {...?_seen, for (final n in list.items) n.id};
      if (fresh.isEmpty) return;

      final local = _ref.read(localNotificationServiceProvider);
      // "Cài đặt thông báo" off: the list, badge and balances still update.
      final show = _ref.read(prefsServiceProvider).systemNotificationsEnabled;
      // Oldest first so that the newest ends up on top of the shade.
      for (final n in show ? fresh.reversed : const <AppNotification>[]) {
        await local.show(
          id: n.id.hashCode & 0x7fffffff,
          title: n.title,
          body: n.body,
          payload: n.txId,
        );
      }
      _ref.invalidate(jarsProvider);
      _ref.invalidate(historyProvider);
      _ref.invalidate(planProgressProvider);
      _ref.invalidate(monthlyStatsProvider);
      _ref.invalidate(spendByJarProvider);
      await _ref.read(sessionProvider.notifier).refreshProfile();
    } catch (_) {
      // Ignored: polling is best effort.
    } finally {
      _polling = false;
    }
  }
}

/// Alive while the main shell is shown (signed in); disposed on sign-out so
/// the next user starts with a fresh "seen" set.
final notificationPollerProvider = Provider.autoDispose<NotificationPoller>((
  ref,
) {
  final poller = NotificationPoller(ref);
  ref.onDispose(poller.stop);
  return poller;
});

/// "Cài đặt thông báo": whether new notifications are also shown as system
/// notifications (stored in preferences, default on).
class SystemNotificationsController extends Notifier<bool> {
  @override
  bool build() => ref.read(prefsServiceProvider).systemNotificationsEnabled;

  /// Turning it on asks for the Android 13+ permission again.
  Future<void> set(bool enabled) async {
    state = enabled;
    await ref.read(prefsServiceProvider).setSystemNotificationsEnabled(enabled);
    if (enabled) {
      try {
        await ref.read(localNotificationServiceProvider).requestPermission();
      } catch (_) {
        // The switch still works; Android may show nothing without permission.
      }
    }
  }
}

final systemNotificationsProvider =
    NotifierProvider<SystemNotificationsController, bool>(
      SystemNotificationsController.new,
    );
