import 'package:flutter/material.dart';
import 'package:flux/app/modules/dashboard/controllers/dashboard_controller.dart';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/routes/app_pages.dart';
import '../controllers/wallets_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/core/utils/money_format.dart';

class WalletsOverviewView extends GetView<WalletsController> {
  const WalletsOverviewView({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkSurface
          : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: isDark ? Colors.white : Colors.black,
          ),
          onPressed: () => Get.back(),
        ),
        title: Text(
          'My Wallets',
          style: GoogleFonts.manrope(
            color: isDark ? Colors.white : Colors.black,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.add_rounded, color: AppColors.primary),
            onPressed: () => Get.toNamed(Routes.ADD_WALLET),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: controller.fetchWallets,
          child: Obx(() {
            if (controller.isLoading.value && controller.wallets.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }

            if (controller.wallets.isEmpty) {
              return _buildEmptyState(isDark);
            }

            return ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: controller.wallets.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _buildNetWorthCard(isDark);
                }
                final wallet = controller.wallets[index - 1];
                return _buildWalletCard(wallet, isDark);
              },
            );
          }),
        ),
      ),
    );
  }

  Widget _buildNetWorthCard(bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TOTAL NET WORTH',
            style: GoogleFonts.plusJakartaSans(
              color: Colors.black.withValues(alpha: 0.5),
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${Get.find<SettingsService>().symbol}${_formatAmount(controller.netWorth.value)}',
            style: GoogleFonts.dmMono(
              color: Colors.black,
              fontSize: 32,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildNetWorthStat(
                'Income',
                controller.totalIncome.value,
                Icons.arrow_downward_rounded,
              ),
              _buildNetWorthStat(
                'Spent',
                controller.totalSpent.value,
                Icons.arrow_upward_rounded,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNetWorthStat(String label, double value, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 12, color: Colors.black.withValues(alpha: 0.5)),
            const SizedBox(width: 4),
            Text(
              label.toUpperCase(),
              style: GoogleFonts.plusJakartaSans(
                color: Colors.black.withValues(alpha: 0.5),
                fontSize: 9,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${Get.find<SettingsService>().symbol}${_formatAmount(value)}',
          style: GoogleFonts.dmMono(
            color: Colors.black,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildWalletCard(dynamic wallet, bool isDark) {
    final type = wallet['type']?.toString() ?? 'bank';
    final name = wallet['name']?.toString() ?? 'Wallet';
    final balance = (wallet['balance'] as num?)?.toDouble() ?? 0.0;

    IconData getIcon() {
      switch (type.toLowerCase()) {
        case 'bank':
          return Icons.account_balance_rounded;
        case 'cash':
          return Icons.payments_rounded;
        case 'digital':
          return Icons.account_balance_wallet_rounded;
        case 'card':
          return Icons.credit_card_rounded;
        default:
          return Icons.account_balance_wallet_rounded;
      }
    }

    final isActive = wallet['id']?.toString() == controller.activeWalletId;
    return InkWell(
      // Make it the wallet the app shows, and go back to Home.
      onTap: () async {
        await controller.switchWallet(wallet['id'].toString());
        Get.until((route) => route.isFirst || route.settings.name == Routes.DASHBOARD);
        if (Get.isRegistered<DashboardController>()) Get.find<DashboardController>().changeTab(0);
        Get.snackbar('Wallet', 'Now showing $name.');
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.black.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.black.withValues(alpha: 0.05),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                getIcon(),
                color: isDark ? Colors.white70 : Colors.black87,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: GoogleFonts.manrope(
                      color: isDark ? Colors.white : Colors.black,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    type.toUpperCase(),
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark ? Colors.white38 : Colors.black38,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${Get.find<SettingsService>().symbol}${_formatAmount(balance)}',
                  style: GoogleFonts.dmMono(
                    color: isDark ? Colors.white : Colors.black,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (isActive)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'IN USE',
                      style: GoogleFonts.plusJakartaSans(
                        color: AppColors.onPrimary,
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                if (wallet['is_default'] == true)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'DEFAULT',
                      style: GoogleFonts.plusJakartaSans(
                        color: AppColors.primary,
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
            IconButton(
              tooltip: 'Edit wallet',
              onPressed: () => showEditWalletSheet(Map<String, dynamic>.from(wallet as Map)),
              icon: Icon(Icons.edit_outlined, color: isDark ? Colors.white54 : Colors.black45, size: 20),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.account_balance_wallet_outlined,
            size: 64,
            color: isDark ? Colors.white10 : Colors.black12,
          ),
          const SizedBox(height: 16),
          Text(
            'No wallets yet',
            style: GoogleFonts.manrope(
              color: isDark ? Colors.white54 : Colors.black54,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Get.toNamed(Routes.ADD_WALLET),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Add Your First Wallet'),
          ),
        ],
      ),
    );
  }

  String _formatAmount(double amount) {
    return moneyFormat('#,##,###.##').format(amount);
  }
}
