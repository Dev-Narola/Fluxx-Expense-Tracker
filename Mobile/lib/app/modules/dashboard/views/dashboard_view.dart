import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../analytics/controllers/analytics_controller.dart';
import '../../analytics/views/analytics_view.dart';
import '../../borrow_lend/views/borrow_lend_view.dart';
import '../../settings/views/settings_view.dart';
import '../../subscriptions/controllers/subscriptions_controller.dart';
import '../../wallets/controllers/wallets_controller.dart';
import '../../../core/values/app_colors.dart';
import '../../../routes/app_pages.dart';
import 'widgets/home_content_view.dart';
import '../controllers/dashboard_controller.dart';
import '../../../core/services/sms_service.dart' as flux_sms;

class DashboardView extends GetView<DashboardController> {
  const DashboardView({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screens = <Widget>[
      HomeScreen(
        walletController: Get.find<WalletsController>(),
        subscriptionController: Get.find<SubscriptionsController>(),
      ),
      AnalyticsScreen(controller: Get.find<AnalyticsController>()),
      BorrowLendHomeScreen(),
      SettingsScreen(),
    ];

    return Scaffold(
      body: Obx(() => IndexedStack(
        index: controller.currentIndex.value,
        children: screens,
      )),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Get.toNamed(Routes.ADD_TRANSACTION),
        backgroundColor: AppColors.primary,
        shape: const CircleBorder(),
        elevation: 4,
        child: const Icon(
          Icons.add,
          color: AppColors.onPrimary,
          size: 28,
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        elevation: 0,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _navIcon(Icons.home_rounded, 0, isDark),
            _navIcon(Icons.analytics_rounded, 1, isDark),
            const SizedBox(width: 48),
            _navIcon(Icons.swap_horiz_rounded, 2, isDark),
            _navIcon(Icons.settings_rounded, 3, isDark),
          ],
        ),
      ),
    );
  }

  Widget _navIcon(IconData icon, int index, bool isDark) {
    return Obx(() {
      final isActive = controller.currentIndex.value == index;
      return IconButton(
        icon: Icon(
          icon,
          color: isActive
              ? AppColors.primary
              : (isDark
                    ? AppColors.textDarkSecondary
                    : AppColors.textLightSecondary),
          size: 24,
        ),
        onPressed: () => controller.changeTab(index),
      );
    });
  }
}
