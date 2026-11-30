/// A notification of the signed-in user (`GET /notifications`).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.read,
    this.createdAt,
    this.txId,
  });

  factory AppNotification.fromMap(Map<String, dynamic> map) => AppNotification(
    id: map['id'] as String,
    title: map['title'] as String? ?? '',
    body: map['body'] as String? ?? '',
    read: map['read'] as bool? ?? false,
    createdAt: map['createdAt'] == null
        ? null
        : DateTime.parse(map['createdAt'] as String),
    txId: map['txId'] as String?,
  );

  final String id;
  final String title;
  final String body;
  final bool read;
  final DateTime? createdAt;

  /// Transaction the notification is about.
  final String? txId;

  AppNotification copyWith({bool? read}) => AppNotification(
    id: id,
    title: title,
    body: body,
    read: read ?? this.read,
    createdAt: createdAt,
    txId: txId,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'body': body,
    'read': read,
    'createdAt': createdAt?.toUtc().toIso8601String(),
    'txId': txId,
  };

  @override
  bool operator ==(Object other) =>
      other is AppNotification &&
      other.id == id &&
      other.title == title &&
      other.body == body &&
      other.read == read &&
      other.createdAt == createdAt &&
      other.txId == txId;

  @override
  int get hashCode => Object.hash(id, title, body, read, createdAt, txId);
}

/// One page of notifications (newest first) and the total unread count.
class NotificationList {
  const NotificationList({required this.unreadCount, required this.items});

  factory NotificationList.fromMap(Map<String, dynamic> map) =>
      NotificationList(
        unreadCount: (map['unreadCount'] as num?)?.toInt() ?? 0,
        items: [
          for (final item in map['items'] as List<dynamic>? ?? const [])
            AppNotification.fromMap(item as Map<String, dynamic>),
        ],
      );

  static const empty = NotificationList(unreadCount: 0, items: []);

  final int unreadCount;
  final List<AppNotification> items;

  /// Same list with [id] marked read (local update around the API call).
  NotificationList markRead(String id) {
    final wasUnread = items.any((n) => n.id == id && !n.read);
    return NotificationList(
      unreadCount: wasUnread && unreadCount > 0 ? unreadCount - 1 : unreadCount,
      items: [for (final n in items) n.id == id ? n.copyWith(read: true) : n],
    );
  }

  NotificationList markAllRead() => NotificationList(
    unreadCount: 0,
    items: [for (final n in items) n.copyWith(read: true)],
  );
}
