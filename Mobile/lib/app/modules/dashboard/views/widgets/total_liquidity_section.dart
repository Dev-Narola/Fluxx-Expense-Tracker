import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:get/get.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/core/utils/money_format.dart';

class TotalLiquiditySection extends StatelessWidget {
  final double balance;
  final double monthlyInflow;
  final double efficiency;
  final VoidCallback onAnalyzeTap;
  /// Below the user's low-balance limit (C2): the balance turns red.
  final bool isLow;
  /// The active wallet's name; tapping it switches wallet when there are several.
  final String label;
  final VoidCallback? onLabelTap;

  const TotalLiquiditySection({
    super.key,
    required this.balance,
    required this.monthlyInflow,
    required this.efficiency,
    required this.onAnalyzeTap,
    this.isLow = false,
    this.label = 'TOTAL LIQUIDITY',
    this.onLabelTap,
  });

  String _formatCurrency(double amount) {
    final formatter = moneyFormat('#,##,###.##');
    return '${Get.find<SettingsService>().symbol}${formatter.format(amount)}';
  }

  String _formatCompact(double amount) {
    if (amount >= 1000) {
      return '+${Get.find<SettingsService>().symbol}${(amount / 1000).toStringAsFixed(1)}k';
    }
    return '+${Get.find<SettingsService>().symbol}${amount.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? AppColors.primary : const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Label: the active wallet, tap to switch
            GestureDetector(
              onTap: onLabelTap,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark
                          ? AppColors.onPrimary.withValues(alpha: 0.6)
                          : AppColors.primary.withValues(alpha: 0.7),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.5,
                    ),
                  ),
                  ),
                  if (onLabelTap != null)
                    Icon(
                      Icons.expand_more_rounded,
                      size: 16,
                      color: isDark
                          ? AppColors.onPrimary.withValues(alpha: 0.6)
                          : AppColors.primary.withValues(alpha: 0.7),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Amount: counts up on opening, red when below the limit (C2).
            // The card is lime in dark mode, so it needs the darker red there.
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: balance),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => Text(
                _formatCurrency(value),
                style: GoogleFonts.dmMono(
                  color: isLow
                      ? (isDark ? AppColors.errorLight : AppColors.error)
                      : (isDark ? AppColors.onPrimary : AppColors.primary),
                  fontSize: 32,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -1.0,
                ),
              ),
            ),
            if (isLow)
              Text(
                'Below your low-balance limit',
                style: GoogleFonts.plusJakartaSans(
                  color: isDark ? AppColors.errorLight : AppColors.error,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            const Spacer(),

            // Stats row
            Row(
              children: [
                _buildStat(
                  label: 'Monthly Inflow',
                  value: _formatCompact(monthlyInflow),
                  isDark: isDark,
                ),
                const SizedBox(width: 16),
                _buildStat(
                  label: 'Efficiency',
                  value: '${efficiency.toStringAsFixed(0)}%',
                  isDark: isDark,
                ),
                const Spacer(),
                _buildAnalyzeButton(isDark),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStat({
    required String label,
    required String value,
    required bool isDark,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.onPrimary.withValues(alpha: 0.5)
                : Colors.white.withValues(alpha: 0.4),
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.dmMono(
            color: isDark ? AppColors.onPrimary : AppColors.primary,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildAnalyzeButton(bool isDark) {
    return GestureDetector(
      onTap: onAnalyzeTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? AppColors.onPrimary : AppColors.primary,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          'ANALYZE',
          style: GoogleFonts.plusJakartaSans(
            color: isDark ? AppColors.primary : AppColors.onPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}
