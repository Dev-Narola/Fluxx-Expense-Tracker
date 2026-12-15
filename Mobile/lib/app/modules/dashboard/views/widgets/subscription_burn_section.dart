import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/constants/colors.dart';
import 'package:get/get.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/core/utils/money_format.dart';

class SubscriptionBurnSection extends StatelessWidget {
  final double monthlyBurn;
  final int activeCount;
  final VoidCallback onTap;
  /// The server's yearly total (E3); otherwise twelve months of [monthlyBurn].
  final double? annualProjection;

  const SubscriptionBurnSection({
    super.key,
    required this.monthlyBurn,
    required this.activeCount,
    required this.onTap,
    this.annualProjection,
  });

  String _formatCurrency(double amount) {
    final formatter = moneyFormat('#,##,###');
    return '${Get.find<SettingsService>().symbol}${formatter.format(amount)}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: GestureDetector(
        onTap: onTap,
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
              // Label
              Text(
                'MONTHLY BURN',
                style: GoogleFonts.plusJakartaSans(
                  color: isDark
                      ? AppColors.onPrimary.withValues(alpha: 0.6)
                      : AppColors.primary.withValues(alpha: 0.7),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),

              // Amount
              Text(
                _formatCurrency(monthlyBurn),
                style: GoogleFonts.dmMono(
                  color: isDark ? AppColors.onPrimary : AppColors.primary,
                  fontSize: 32,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -1.0,
                ),
              ),
              const SizedBox(height: 16),

              // Stats row
              Row(
                children: [
                  _buildStat(
                    label: 'Active Subs',
                    value: '$activeCount Services',
                    isDark: isDark,
                  ),
                  const SizedBox(width: 16),
                  _buildStat(
                    label: 'Per year',
                    value: _formatCurrency(annualProjection ?? monthlyBurn * 12),
                    isDark: isDark,
                  ),
                  const Spacer(),
                  _buildManageButton(isDark),
                ],
              ),
            ],
          ),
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

  Widget _buildManageButton(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.onPrimary : AppColors.primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'MANAGE',
        style: GoogleFonts.plusJakartaSans(
          color: isDark ? AppColors.primary : AppColors.onPrimary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

