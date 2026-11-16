import 'package:flutter/material.dart';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/widgets/app_bars/home_app_bar.dart';
import 'package:flux/app/modules/dashboard/views/widgets/ledger_list.dart';
import 'package:flux/app/modules/dashboard/views/widgets/quick_actions_row.dart';
import 'package:flux/app/modules/dashboard/views/widgets/sync_issues_section.dart';
import 'package:flux/app/modules/dashboard/views/widgets/subscription_burn_section.dart';
import 'package:flux/app/modules/dashboard/views/widgets/total_liquidity_section.dart';
import 'package:flux/app/modules/dashboard/views/widgets/sms_detection_section.dart';
import 'package:flux/app/modules/subscriptions/controllers/subscriptions_controller.dart';
import 'package:flux/app/modules/wallets/controllers/wallets_controller.dart';
import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/app/modules/dashboard/controllers/dashboard_controller.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.walletController,
    required this.subscriptionController,
  });

  final WalletController walletController;
  final SubscriptionController subscriptionController;

  @override
  Widget build(BuildContext context) {
    final dashboardController = Get.find<DashboardController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      color: isDark ? AppColors.darkSurface : AppColors.lightBackground,
      child: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            walletController.fetchWallets(),
            subscriptionController.fetchAll(),
          ]);
        },
        color: AppColors.primary,
        backgroundColor: isDark
            ? AppColors.darkSurfaceContainer
            : AppColors.lightSurface,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                children: [
                  const HomeAppBar(),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 200,
                    child: PageView(
                      controller: dashboardController.pageController,
                      onPageChanged: dashboardController.changeHomePage,
                      children: [
                        Obx(
                          () => TotalLiquiditySection(
                            balance: walletController.balance.value,
                            isLow: walletController.isLow.value,
                            label: walletController.activeWallet.value?['name']?.toString() ??
                                'Total liquidity',
                            onLabelTap: walletController.wallets.length > 1 ? showWalletSwitcher : null,
                            monthlyInflow:
                                walletController.incomeThisMonth.value,
                            efficiency: _calculateEfficiency(
                              walletController.incomeThisMonth.value,
                              walletController.spentThisMonth.value,
                            ),
                            onAnalyzeTap: () => Get.toNamed(Routes.ANALYTICS),
                          ),
                        ),
                        Obx(
                          () => SubscriptionBurnSection(
                            monthlyBurn:
                                subscriptionController.monthlyBurn.value,
                            // annualProjection: subscriptionController.annualBurn.value,
                            activeCount:
                                subscriptionController.subscriptions.length,
                            onTap: () => Get.toNamed(Routes.SUBSCRIPTIONS),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Obx(
                    () => _buildPageIndicator(
                      dashboardController.homePageCurrentIndex.value,
                      isDark,
                    ),
                  ),
                  const SyncIssuesSection(),
                  const SmsDetectionSection(),
                  const SizedBox(height: 22),
                  QuickActionsRow(
                    onPayTap: () => Get.toNamed(Routes.ADD_INCOME),
                    onScanTap: () => Get.toNamed(Routes.ADD_TRANSACTION),
                    onBillsTap: () => Get.toNamed(Routes.SUBSCRIPTIONS),
                    onMoreTap: () => Get.toNamed(Routes.BUDGET),
                  ),
                  const SizedBox(height: 28),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Obx(() {
                      if (walletController.isLoading.value) {
                        return Padding(
                          padding: const EdgeInsets.all(40),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                              strokeWidth: 2,
                            ),
                          ),
                        );
                      }

                      return LedgerList(
                        // toList() reads the list here, so a new wallet's rows redraw it.
                        transactions: walletController.transactions.toList(),
                        onViewAllTap: () {
                          Get.toNamed(Routes.TRANSACTIONS);
                        },
                      );
                    }),
                  ),
                  const SizedBox(height: 80),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _calculateEfficiency(double income, double spent) {
    if (income <= 0) return 0;
    return ((income - spent) / income * 100).clamp(0, 100);
  }

  Widget _buildPageIndicator(int currentPage, bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(2, (index) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          height: 8,
          width: currentPage == index ? 24 : 8,
          decoration: BoxDecoration(
            color: currentPage == index
                ? AppColors.primary
                : (isDark ? Colors.white24 : Colors.black12),
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}
