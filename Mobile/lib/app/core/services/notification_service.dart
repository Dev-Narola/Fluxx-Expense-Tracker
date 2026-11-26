import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/network/notification_api_service.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/core/services/sms_service.dart';
import 'package:flux/app/modules/borrow_lend/controllers/borrow_lend_controller.dart';
import 'package:flux/app/routes/app_pages.dart';

/// Where a tapped push should open (I1): a route and its arguments.
({String route, Object? arguments}) routeForNotification(Map<String, dynamic> data) {
  final type = data['type']?.toString() ?? '';
  String? id(String key) {
    final value = data[key]?.toString();
    return value == null || value.isEmpty ? null : value;
  }

  switch (type) {
    case 'subscription_reminder':
    case 'subscription_renewed':
    case 'subscription_trial_ending':
      final sub = id('subscription_id');
      return sub == null
          ? (route: Routes.SUBSCRIPTIONS, arguments: null)
          : (route: Routes.SUBSCRIPTION_DETAIL, arguments: sub);
    case 'budget_warning':
    case 'budget_exceeded':
      final category = id('category_id');
      return category == null
          ? (route: Routes.BUDGET, arguments: null)
          : (
              route: Routes.ANALYTICS_CATEGORY_DETAIL,
              arguments: {
                'categoryId': category,
                'categoryName': data['category_name']?.toString() ?? 'Category',
                'categoryColor': AppColors.primary,
              },
            );
    case 'low_balance':
      return (route: Routes.WALLETS, arguments: null);
    case 'expense_saved':
    case 'recurring_due':
      final expense = id('expense_id');
      return expense == null
          ? (route: Routes.TRANSACTIONS, arguments: null)
          : (route: Routes.TRANSACTION_DETAIL, arguments: expense);
    case 'income_added':
    case 'daily_summary':
      return (route: Routes.TRANSACTIONS, arguments: null);
    case 'loan_due':
    case 'sms_sent':
    case 'sms_failed':
    case 'settlement':
    case 'ledger_shared':
    case 'ledger_linked':
    case 'ledger_match':
      final contact = id('contact_id');
      return contact == null
          ? (route: Routes.BORROW_LEND, arguments: null)
          : (route: Routes.CONTACT_LEDGER, arguments: contact);
    default:
      if (type.startsWith('security_')) return (route: Routes.SETTINGS, arguments: null);
      return (route: Routes.NOTIFICATIONS, arguments: null);
  }
}

const _smsAddAction = 'sms_add';
const _smsCancelAction = 'sms_cancel';

/// Cancel on a bank-SMS notification, when Android runs it away from the app's UI.
@pragma('vm:entry-point')
void smsNotificationBackgroundHandler(NotificationResponse response) {
  if (response.actionId != _smsCancelAction) return;
  try {
    final id = (jsonDecode(response.payload ?? '{}') as Map)['external_id'];
    if (id != null) IsolateNameServer.lookupPortByName(smsDismissPortName)?.send(id.toString());
  } catch (_) {}
}

/// Notification id for a detected payment, the same every run so it can be cancelled.
int _detectedId(String externalId) =>
    int.tryParse(externalId.length > 7 ? externalId.substring(0, 7) : externalId, radix: 16) ??
    externalId.hashCode;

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
  final _local = FlutterLocalNotificationsPlugin();
  static const _channel = AndroidNotificationDetails(
    'flux_default',
    'Flux notifications',
    importance: Importance.high,
    priority: Priority.high,
  );

  /// A tap that arrived before the PIN was entered; opened after unlock (I2).
  Map<String, dynamic>? _pendingTap;

  Future<NotificationService> init() async {
    await _initLocalNotifications();
    await _initFirebaseMessaging();
    await refreshNotifications();
    return this;
  }

  Future<void> _initLocalNotifications() async {
    try {
      await _local.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
        onDidReceiveNotificationResponse: (response) {
          final data = _decode(response.payload);
          if (data == null) return;
          if (response.actionId == _smsCancelAction) {
            final id = data['external_id']?.toString();
            if (id != null && Get.isRegistered<SmsService>()) Get.find<SmsService>().dismissPending(id);
            return;
          }
          _handleNotificationTap(data);
        },
        onDidReceiveBackgroundNotificationResponse: smsNotificationBackgroundHandler,
      );
      // Opened from one of our notifications while the app was closed: handle it after the PIN.
      final launch = await _local.getNotificationAppLaunchDetails();
      final response = launch?.notificationResponse;
      if (launch?.didNotificationLaunchApp == true && response?.actionId != _smsCancelAction) {
        _pendingTap = _decode(response?.payload);
      }
    } catch (e) {
      Get.log('[NotificationService] Local notifications unavailable: $e');
    }
  }

  Map<String, dynamic>? _decode(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(payload) as Map);
    } catch (_) {
      return null;
    }
  }

  /// "You spent ₹450 at Swiggy. Add it?" with Add and Cancel, for a payment read from bank SMS.
  Future<void> showDetectedTransaction(Map<String, dynamic> item) async {
    final id = item['external_id']?.toString();
    if (id == null) return;
    final symbol = Get.isRegistered<SettingsService>() ? Get.find<SettingsService>().symbol : '₹';
    final amount = '$symbol${item['amount']}';
    final expense = item['type'] == 'expense';
    try {
      await _local.show(
        _detectedId(id),
        expense ? 'You spent $amount' : 'You received $amount',
        '${item['title'] ?? 'Bank SMS'}. Do you want to add it to Flux?',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'flux_sms',
            'Payments from bank SMS',
            channelDescription: 'Asks before adding a payment read from a bank SMS',
            importance: Importance.high,
            priority: Priority.high,
            actions: [
              AndroidNotificationAction(_smsAddAction, 'Add', showsUserInterface: true),
              AndroidNotificationAction(_smsCancelAction, 'Cancel'),
            ],
          ),
        ),
        payload: jsonEncode({'type': 'sms_detected', 'external_id': id}),
      );
    } catch (e) {
      Get.log('[NotificationService] Could not show the SMS notification: $e');
    }
  }

  Future<void> cancelDetectedTransaction(String externalId) => cancelNotification(_detectedId(externalId));

  Future<void> cancelNotification(int id) async {
    try {
      await _local.cancel(id);
    } catch (_) {}
  }

  /// FCM doesn't display pushes while the app is open, so show them here (I3).
  Future<void> _showForeground(RemoteMessage message) async {
    final title = message.notification?.title ?? message.data['title']?.toString();
    final body = message.notification?.body ?? message.data['body']?.toString();
    if (title == null && body == null) return;
    try {
      await _local.show(
        message.hashCode,
        title,
        body,
        const NotificationDetails(android: _channel, iOS: DarwinNotificationDetails()),
        payload: jsonEncode(message.data),
      );
    } catch (e) {
      Get.log('[NotificationService] Could not show a foreground push: $e');
    }
  }

  /// Opens a tap saved while the app was locked or starting (I2). Called after unlock.
  void openPendingTap() {
    final data = _pendingTap;
    _pendingTap = null;
    if (data != null) {
      // Let the unlock navigation finish first.
      Future.delayed(const Duration(milliseconds: 300), () => _handleNotificationTap(data));
    }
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

    // Foreground: show it, then refresh the list (I3).
    FirebaseMessaging.onMessage.listen((message) {
      _showForeground(message);
      refreshNotifications();
      // A linked friend changed the shared ledger: show it without a manual refresh.
      if ((message.data['type']?.toString() ?? '').startsWith('ledger_') &&
          Get.isRegistered<BorrowLendController>()) {
        Get.find<BorrowLendController>().refreshAll();
      }
    });

    // Tapped while the app was closed: wait for the PIN before opening (I2).
    final initial = await messaging.getInitialMessage();
    if (initial != null) _pendingTap = initial.data;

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
    // Never open anything over the lock screen; it opens after the PIN.
    if (Get.currentRoute == Routes.APP_LOCK || Get.currentRoute == Routes.SPLASH) {
      _pendingTap = data;
      return;
    }
    if (data['type'] == 'sms_review') {
      // The app is open now; the Home screen shows the payment to add.
      Get.until((route) => route.isFirst || route.settings.name == Routes.DASHBOARD);
      return;
    }
    if (data['type'] == 'sms_detected') {
      final id = data['external_id']?.toString();
      if (id != null && Get.isRegistered<SmsService>()) Get.find<SmsService>().openDetected(id);
      return;
    }
    final target = routeForNotification(data);
    Get.toNamed(target.route, arguments: target.arguments);
    refreshNotifications();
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
