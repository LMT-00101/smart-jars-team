import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// System notifications shown by the app itself (no push / FCM): used while
/// the app is open, when polling finds new notifications.
abstract class LocalNotificationService {
  /// Sets the plugin up; [onTap] receives the payload of a tapped notification.
  Future<void> init({void Function(String? payload)? onTap});

  /// Asks for the notification permission (Android 13+). True when granted.
  Future<bool> requestPermission();

  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  });
}

class PluginLocalNotificationService implements LocalNotificationService {
  PluginLocalNotificationService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const _channelId = 'transactions';
  static const _channelName = 'Giao dịch';
  static const _channelDescription = 'Nhận tiền, chuyển tiền và các giao dịch';

  @override
  Future<void> init({void Function(String? payload)? onTap}) async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (response) =>
          onTap?.call(response.payload),
    );
    _ready = true;
  }

  @override
  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? true;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_ready) return;
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      payload: payload,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }
}
