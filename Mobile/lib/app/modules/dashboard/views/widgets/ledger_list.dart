import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';

import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/services/settings_service.dart';

class LedgerList extends StatelessWidget {
  final List<dynamic> transactions;
  final VoidCallback onViewAllTap;

  const LedgerList({
    super.key,
    required this.transactions,
    required this.onViewAllTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent Ledger',
                style: GoogleFonts.manrope(
                  color: isDark
                      ? AppColors.textDarkPrimary
                      : AppColors.textLightPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              GestureDetector(
                onTap: onViewAllTap,
                child: Text(
                  'VIEW ALL',
                  style: GoogleFonts.plusJakartaSans(
                    color: AppColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Transaction list
          if (transactions.isEmpty)
            _buildEmptyState(isDark)
          else
            ...transactions.take(5).map((txn) => _buildLedgerItem(txn, isDark)),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
        border: isDark
            ? null
            : Border.all(color: AppColors.lightOutline.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            color: isDark
                ? AppColors.textDarkSecondary.withValues(alpha: 0.4)
                : AppColors.textLightSecondary.withValues(alpha: 0.3),
            size: 48,
          ),
          const SizedBox(height: 12),
          Text(
            'No transactions yet',
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLedgerItem(dynamic txn, bool isDark) {
    final isCredit = txn['type'] == 'credit';
    final description = txn['description'] ?? 'Transaction';
    final source = txn['source'] ?? '';
    final amount = (txn['amount'] as num?)?.toDouble() ?? 0.0;

    return InkWell(
      onTap: () {
        if (txn['source'] == 'expense') {
          final refId = txn['reference_id'];
          if (refId != null) {
                        Get.toNamed(
                          Routes.TRANSACTION_DETAIL,
                          arguments: refId.toString(),
                        );
          }
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceContainer
              : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(16),
          border: isDark
              ? null
              : Border.all(
                  color: AppColors.lightOutline.withValues(alpha: 0.3),
                ),
        ),
        child: Row(
          children: [
            // Icon
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isCredit
                    ? AppColors.success.withValues(alpha: 0.1)
                    : AppColors.error.withValues(alpha: 0.1),
              ),
              child: Icon(
                isCredit ? Icons.south_west_rounded : Icons.north_east_rounded,
                color: isCredit ? AppColors.success : AppColors.error,
                size: 18,
              ),
            ),
            const SizedBox(width: 14),

            // Title & subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    description,
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark
                          ? AppColors.textDarkPrimary
                          : AppColors.textLightPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    source,
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark
                          ? AppColors.textDarkSecondary
                          : AppColors.textLightSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            // Amount
            Text(
              '${isCredit ? '+' : '-'}${Get.find<SettingsService>().symbol}${amount.toStringAsFixed(2)}',
              style: GoogleFonts.dmMono(
                color: isCredit
                    ? AppColors.success
                    : (isDark
                          ? AppColors.textDarkPrimary
                          : AppColors.textLightPrimary),
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

