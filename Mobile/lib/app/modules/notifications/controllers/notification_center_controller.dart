import 'package:get/get.dart';
import 'package:flux/app/core/network/notification_api_service.dart';
import 'package:flux/app/core/services/notification_service.dart';

class NotificationCenterController extends GetxController {
  final NotificationService _notificationService;

  NotificationCenterController({required NotificationService notificationService})
      : _notificationService = notificationService;

  RxList<FluxNotification> get notifications => _notificationService.notifications;
  RxInt get unreadCount => _notificationService.unreadCount;
  RxBool get isLoading => _notificationService.isLoading;

  bool get hasUnread => unreadCount.value > 0;

  @override
  void onInit() {
    super.onInit();
    _notificationService.refreshNotifications();
  }

  @override
  Future<void> refresh() => _notificationService.refreshNotifications();

  Future<void> markAllRead() => _notificationService.markAllRead();

  Future<void> markRead(FluxNotification notification) =>
      _notificationService.markRead(notification);

  Future<void> deleteNotification(String id) =>
      _notificationService.deleteNotification(id);

  String formatTimeAgo(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${(diff.inDays / 7).floor()}w ago';
  }

  String iconForType(String type) {
    switch (type) {
      case 'security_login':
      case 'security_password_changed':
      case 'security_pin_changed':
        return '🔐';
      case 'expense_saved':
      case 'subscription_renewed':
        return '💸';
      case 'subscription_reminder':
      case 'subscription_trial_ending':
        return '📅';
      case 'low_balance':
        return '⚠️';
      case 'income_added':
        return '💰';
      default:
        return '🔔';
    }
  }
}
