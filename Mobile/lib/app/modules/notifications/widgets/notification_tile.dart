import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flux/app/core/network/notification_api_service.dart';
import 'package:flux/app/core/constants/colors.dart';

class NotificationTile extends StatelessWidget {
  final FluxNotification notification;
  final bool isDark;
  final VoidCallback onTap;
  final String Function(DateTime) formatTimeAgo;
  final String Function(String) iconForType;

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
              : AppColors.primary.withValues(alpha: isDark ? 0.08 : 0.04),
          borderRadius: BorderRadius.circular(16),
          border: notification.isRead
              ? null
              : Border.all(color: AppColors.primary.withValues(alpha: 0.15)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _colorForType(notification.type).withValues(alpha: 0.1),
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
                          .withValues(alpha: 0.7),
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

  Color _colorForType(String type) {
    if (type.startsWith('security')) return AppColors.error;
    if (type.startsWith('subscription')) return AppColors.primary;
    if (type == 'expense_saved') return AppColors.success;
    if (type == 'low_balance') return Colors.amber;
    return AppColors.primary;
  }
}
