import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/constants/colors.dart';

import '../controllers/notification_center_controller.dart';
import '../widgets/notification_tile.dart';

class NotificationCenterScreen extends GetView<NotificationCenterController> {
  const NotificationCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Notifications'),
      body: Obx(() {
        if (controller.isLoading.value && controller.notifications.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (controller.notifications.isEmpty) {
          return _buildEmptyState(isDark);
        }
        return _buildNotificationList(isDark);
      }),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.06),
            ),
            child: Icon(
              Icons.notifications_none_rounded,
              size: 48,
              color: AppColors.primary.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'No Notifications',
            style: GoogleFonts.manrope(
              color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'You\'re all caught up!',
            style: GoogleFonts.plusJakartaSans(
              color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationList(bool isDark) {
    return Column(
      children: [
        // Mark all read header
        Obx(() {
          if (!controller.hasUnread) return const SizedBox.shrink();
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${controller.unreadCount.value} unread',
                    style: GoogleFonts.plusJakartaSans(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: controller.markAllRead,
                  child: Text(
                    'Mark all as read',
                    style: GoogleFonts.plusJakartaSans(
                      color: AppColors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),

        Expanded(
          child: Obx(() => RefreshIndicator(
            onRefresh: controller.refresh,
            color: AppColors.primary,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              itemCount: controller.notifications.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final notification = controller.notifications[index];
                return Dismissible(
                  key: ValueKey(notification.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                  ),
                  onDismissed: (_) => controller.deleteNotification(notification.id),
                  child: NotificationTile(
                    notification: notification,
                    isDark: isDark,
                    onTap: () => controller.markRead(notification),
                    formatTimeAgo: controller.formatTimeAgo,
                    iconForType: controller.iconForType,
                  ),
                );
              },
            ),
          )),
        ),
      ],
    );
  }

}
