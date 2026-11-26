import 'package:dio/dio.dart';

/// Remote model for a notification returned by the backend.
/// Backend notification model returned by the Flux API.
/// Named FluxNotification to avoid collision with Firebase's own RemoteNotification class.
class FluxNotification {
  final String id;
  final String type;
  final String title;
  final String body;
  final Map<String, dynamic> payload;
  final bool isRead;
  final DateTime createdAt;

  FluxNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.payload,
    required this.isRead,
    required this.createdAt,
  });

  factory FluxNotification.fromJson(Map<String, dynamic> json) {
    return FluxNotification(
      id: json['id'] as String? ?? '',
      type: json['type'] as String? ?? 'system',
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      payload: (json['payload'] as Map<String, dynamic>?) ?? {},
      isRead: json['is_read'] as bool? ?? false,
      createdAt: _serverTime(json['created_at'] as String?) ?? DateTime.now(),
    );
  }
}

class NotificationApiService {
  final Dio dio;

  NotificationApiService(this.dio);

  /// Registers or refreshes an FCM token for the current device.
  Future<void> registerDeviceToken({
    required String fcmToken,
    required String platform,
    String? deviceId,
  }) async {
    await dio.post('/v1/notifications/device-token', data: {
      'fcm_token': fcmToken,
      'platform': platform,
      'device_id': ?deviceId,
    });
  }

  /// Deactivates the device token on logout.
  Future<void> removeDeviceToken(String fcmToken) async {
    await dio.delete(
      '/v1/notifications/device-token',
      queryParameters: {'fcm_token': fcmToken},
    );
  }

  /// Fetches paginated notification history.
  Future<Map<String, dynamic>> getNotifications({int skip = 0, int limit = 20}) async {
    final response = await dio.get(
      '/v1/notifications',
      queryParameters: {'skip': skip, 'limit': limit},
    );
    return response.data as Map<String, dynamic>;
  }

  /// Fetches the current unread notification count.
  Future<int> getUnreadCount() async {
    final response = await dio.get('/v1/notifications/unread-count');
    return (response.data as Map<String, dynamic>)['unread_count'] as int? ?? 0;
  }

  /// Marks a single notification as read.
  Future<void> markAsRead(String notificationId) async {
    await dio.patch('/v1/notifications/$notificationId/read');
  }

  /// Marks all unread notifications as read.
  Future<void> markAllAsRead() async {
    await dio.patch('/v1/notifications/read-all');
  }

  /// Deletes a single notification from history.
  Future<void> deleteNotification(String notificationId) async {
    await dio.delete('/v1/notifications/$notificationId');
  }

  /// Fetches the user's notification preferences.
  Future<Map<String, dynamic>> getPreferences() async {
    final response = await dio.get('/v1/notifications/preferences');
    return response.data as Map<String, dynamic>;
  }

  /// Updates the user's notification preferences.
  Future<void> updatePreferences(Map<String, dynamic> prefs) async {
    await dio.put('/v1/notifications/preferences', data: prefs);
  }
}

/// Server times are UTC. Older servers sent them without a zone, which Dart reads as
/// local time: five and a half hours off in India.
DateTime? _serverTime(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  final zoned = RegExp(r'(Z|[+-]\d\d:?\d\d)$').hasMatch(raw);
  return DateTime.tryParse(zoned ? raw : '${raw}Z');
}
