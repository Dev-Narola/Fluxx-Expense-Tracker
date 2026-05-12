import 'package:flux/app/core/models/app_notification.dart';
import 'package:flux/app/core/services/notification_service.dart';
import 'package:get/get.dart';

class NotificationCenterController extends GetxController {
  final NotificationService _notificationService;

  NotificationCenterController({
    required NotificationService notificationService,
  }) : _notificationService = notificationService;

  RxList<AppNotification> get notifications =>
      _notificationService.notifications;
  RxInt get unreadCount => _notificationService.unreadCount;

  bool get hasUnread => unreadCount.value > 0;

  void markAllRead() {
    _notificationService.markAllRead();
  }

  void markRead(AppNotification notification) {
    notification.isRead = true;
    notification.save();
    _notificationService.unreadCount.value = notifications
        .where((n) => !n.isRead)
        .length;
    notifications.refresh();
  }

  String formatTimeAgo(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${(diff.inDays / 7).floor()}w ago';
  }

  String iconForType(NotificationType type) {
    switch (type) {
      case NotificationType.transaction:
        return '💰';
      case NotificationType.sms:
        return '📱';
      case NotificationType.security:
        return '🔐';
      case NotificationType.system:
        return '⚙️';
    }
  }
}
