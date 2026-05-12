import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flux/app/core/models/app_notification.dart';
import 'package:flux/core/constants/colors.dart';

class NotificationTile extends StatelessWidget {
  final AppNotification notification;
  final bool isDark;
  final VoidCallback onTap;
  final String Function(DateTime) formatTimeAgo;
  final String Function(NotificationType) iconForType;

  const NotificationTile({
    super.key,
    required this.notification,
    required this.isDark,
    required this.onTap,
    required this.formatTimeAgo,
    required this.iconForType,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: notification.isRead
              ? (isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface)
              : AppColors.primary.withOpacity(isDark ? 0.08 : 0.04),
          borderRadius: BorderRadius.circular(16),
          border: notification.isRead
              ? null
              : Border.all(color: AppColors.primary.withOpacity(0.15)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _colorForType(notification.type).withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Text(
                iconForType(notification.type),
                style: const TextStyle(fontSize: 20),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: GoogleFonts.plusJakartaSans(
                            color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                            fontSize: 14,
                            fontWeight: notification.isRead ? FontWeight.w500 : FontWeight.w700,
                          ),
                        ),
                      ),
                      if (!notification.isRead)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    notification.body,
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    formatTimeAgo(notification.createdAt),
                    style: GoogleFonts.plusJakartaSans(
                      color: (isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary)
                          .withOpacity(0.7),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _colorForType(NotificationType type) {
    switch (type) {
      case NotificationType.transaction:
        return AppColors.primary;
      case NotificationType.sms:
        return AppColors.success;
      case NotificationType.security:
        return AppColors.error;
      case NotificationType.system:
        return Colors.amber;
    }
  }
}
