import 'dart:io';
import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/network/notification_api_service.dart';
import 'package:flux/app/routes/app_pages.dart';

/// Background FCM message handler — must be a top-level function.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Background messages are handled by FCM itself. No action needed here.
}

/// Central Notification service. 
/// 
/// Responsibilities:
/// - Register FCM device token with the backend after login.
/// - Keep an in-memory reactive state of the notification history.
/// - Provide unread count for the notification bell badge.
/// - Sync with the backend API rather than local Hive storage.
class NotificationService extends GetxService {
  final NotificationApiService _apiService;

  NotificationService({required NotificationApiService apiService})
      : _apiService = apiService;

  final notifications = <FluxNotification>[].obs;
  final unreadCount = 0.obs;
  final isLoading = false.obs;

  String? _currentFcmToken;

  Future<NotificationService> init() async {
    await _initFirebaseMessaging();
    await refreshNotifications();
    return this;
  }

  // ── Firebase Messaging Setup ─────────────────────────────────────────

  Future<void> _initFirebaseMessaging() async {
    FirebaseMessaging messaging = FirebaseMessaging.instance;

    // Request permission (required for iOS)
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // Register background handler
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Listen for foreground messages — refresh the notification list
    FirebaseMessaging.onMessage.listen((_) {
      refreshNotifications();
    });

    // Listen for messages that open the app from a notification tap
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleNotificationTap(message.data);
    });

    // Register the FCM token with the backend
    await _registerToken(messaging);

    // Listen for token refreshes (e.g., app reinstall)
    messaging.onTokenRefresh.listen(_onTokenRefresh);
  }

  Future<void> _registerToken(FirebaseMessaging messaging) async {
    try {
      final token = await messaging.getToken();
      if (token == null) return;
      _currentFcmToken = token;

      final platform = Platform.isIOS ? 'ios' : 'android';
      await _apiService.registerDeviceToken(
        fcmToken: token,
        platform: platform,
      );
    } on DioException catch (e) {
      // Not fatal — user can still use the app, they just won't get pushes
      Get.log('[NotificationService] Failed to register FCM token: ${e.message}');
    }
  }

  Future<void> _onTokenRefresh(String newToken) async {
    _currentFcmToken = newToken;
    try {
      final platform = Platform.isIOS ? 'ios' : 'android';
      await _apiService.registerDeviceToken(
        fcmToken: newToken,
        platform: platform,
      );
    } on DioException catch (e) {
      Get.log('[NotificationService] Failed to re-register FCM token: ${e.message}');
    }
  }

  void _handleNotificationTap(Map<String, dynamic> data) {
    final type = data['type'] as String?;
    if (type == null) return;

    switch (type) {
      case 'budget':
        Get.toNamed(Routes.BUDGET);
        break;
      case 'subscription':
        Get.toNamed(Routes.SUBSCRIPTIONS);
        break;
      case 'transaction':
      case 'expense_saved':
        Get.toNamed(Routes.TRANSACTIONS);
        break;
      case 'security':
        Get.toNamed(Routes.SETTINGS);
        break;
      default:
        Get.toNamed(Routes.NOTIFICATIONS);
        break;
    }
  }

  // ── API Communication ────────────────────────────────────────────────

  Future<void> refreshNotifications() async {
    if (isLoading.value) return;
    isLoading.value = true;
    try {
      final response = await _apiService.getNotifications(skip: 0, limit: 30);
      final items = (response['items'] as List<dynamic>? ?? [])
          .map((json) => FluxNotification.fromJson(json as Map<String, dynamic>))
          .toList();
      notifications.assignAll(items);
      unreadCount.value = notifications.where((n) => !n.isRead).length;
    } on DioException catch (e) {
      Get.log('[NotificationService] Failed to fetch notifications: ${e.message}');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> markRead(FluxNotification notification) async {
    try {
      await _apiService.markAsRead(notification.id);
      final index = notifications.indexWhere((n) => n.id == notification.id);
      if (index != -1) {
        notifications[index] = FluxNotification(
          id: notification.id,
          type: notification.type,
          title: notification.title,
          body: notification.body,
          payload: notification.payload,
          isRead: true,
          createdAt: notification.createdAt,
        );
        unreadCount.value = notifications.where((n) => !n.isRead).length;
        notifications.refresh();
      }
    } on DioException catch (e) {
      Get.log('[NotificationService] Failed to mark as read: ${e.message}');
    }
  }

  Future<void> markAllRead() async {
    try {
      await _apiService.markAllAsRead();
      notifications.assignAll(notifications.map((n) => FluxNotification(
        id: n.id,
        type: n.type,
        title: n.title,
        body: n.body,
        payload: n.payload,
        isRead: true,
        createdAt: n.createdAt,
      )).toList());
      unreadCount.value = 0;
    } on DioException catch (e) {
      Get.log('[NotificationService] Failed to mark all read: ${e.message}');
    }
  }

  Future<void> deleteNotification(String id) async {
    try {
      await _apiService.deleteNotification(id);
      notifications.removeWhere((n) => n.id == id);
      unreadCount.value = notifications.where((n) => !n.isRead).length;
    } on DioException catch (e) {
      Get.log('[NotificationService] Failed to delete: ${e.message}');
    }
  }

  /// Deregisters the FCM token from the backend. Call on logout.
  Future<void> deregisterToken() async {
    final token = _currentFcmToken;
    if (token == null) return;
    try {
      await _apiService.removeDeviceToken(token);
    } on DioException catch (e) {
      Get.log('[NotificationService] Failed to deregister token: ${e.message}');
    }
  }
}
