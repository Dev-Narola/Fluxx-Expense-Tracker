import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/services/notification_service.dart';
import '../../../modules/auth/controllers/auth_controller.dart';
import '../../../modules/dashboard/controllers/dashboard_controller.dart';
import '../../../routes/app_pages.dart';
import '../../values/app_colors.dart';

class HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;

  const HomeAppBar({super.key, this.title});

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppBar(
      automaticallyImplyLeading: false,
      centerTitle: false,
      elevation: 0,
      backgroundColor: Colors.transparent,
      title: Obx(
        () => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _getGreeting(),
              style: GoogleFonts.plusJakartaSans(
                color: isDark
                    ? AppColors.textDarkSecondary
                    : AppColors.textLightSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              _titleFor(auth.userName.value),
              style: GoogleFonts.manrope(
                color: isDark
                    ? AppColors.textDarkPrimary
                    : AppColors.textLightPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: _buildNotificationBell(isDark),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: _openProfile,
            child: Obx(
              () => CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                child: Text(
                  _initialFor(auth.userName.value),
                  style: GoogleFonts.plusJakartaSans(
                    color: AppColors.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning ☀️';
    if (hour < 17) return 'Good Afternoon 🌤️';
    if (hour < 21) return 'Good Evening 🌙';
    return 'Good Night 😴';
  }

  String _titleFor(String userName) {
    if (userName.trim().isEmpty) {
      return 'Flux User';
    }
    // Return only the first name if possible
    return userName.trim().split(' ')[0];
  }

  String _initialFor(String userName) {
    if (userName.trim().isEmpty) {
      return 'F';
    }
    return userName.trim().substring(0, 1).toUpperCase();
  }

  Widget _buildNotificationBell(bool isDark) {
    final hasService = Get.isRegistered<NotificationService>();
    if (!hasService) {
      return IconButton(
        icon: Icon(
          Icons.notifications_none_rounded,
          color: isDark
              ? AppColors.textDarkPrimary
              : AppColors.textLightPrimary,
        ),
        onPressed: () => Get.toNamed(Routes.NOTIFICATIONS),
      );
    }

    final notifService = Get.find<NotificationService>();
    return Obx(() {
      final count = notifService.unreadCount.value;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          IconButton(
            icon: Icon(
              Icons.notifications_none_rounded,
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
            ),
            onPressed: () => Get.toNamed(Routes.NOTIFICATIONS),
          ),
          if (count > 0)
            Positioned(
              right: 10,
              top: 10,
              child: Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: AppColors.error,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      );
    });
  }

  void _openProfile() {
    if (Get.isRegistered<DashboardController>()) {
      Get.find<DashboardController>().changeTab(3);
      return;
    }

    Get.snackbar('Profile', 'Profile screen is not available from here yet.');
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
