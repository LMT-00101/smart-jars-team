import '../models/app_notification.dart';
import '../services/api_client.dart';

/// Notifications of the signed-in user (polled by the app, no push).
abstract class NotificationRepository {
  /// `GET /notifications?limit=`: newest first + total unread count.
  Future<NotificationList> list({int limit = 50});

  /// `POST /notifications/{id}/read` (`notification_not_found` when missing).
  Future<AppNotification> markRead(String id);

  /// `POST /notifications/read-all`; returns how many changed.
  Future<int> readAll();
}

class ApiNotificationRepository implements NotificationRepository {
  ApiNotificationRepository(this._api);

  final ApiClient _api;

  @override
  Future<NotificationList> list({int limit = 50}) async {
    final json = await _api.get('/notifications?limit=$limit');
    return NotificationList.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<AppNotification> markRead(String id) async {
    final json = await _api.post(
      '/notifications/${Uri.encodeComponent(id)}/read',
    );
    return AppNotification.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<int> readAll() async {
    final json = await _api.post('/notifications/read-all');
    return ((json as Map<String, dynamic>)['updated'] as num?)?.toInt() ?? 0;
  }
}
