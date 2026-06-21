import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/constants/colors.dart';

class QuickActionsRow extends StatelessWidget {
  final VoidCallback onPayTap;
  final VoidCallback onScanTap;
  final VoidCallback onBillsTap;
  final VoidCallback onMoreTap;

  const QuickActionsRow({
    super.key,
    required this.onPayTap,
    required this.onScanTap,
    required this.onBillsTap,
    required this.onMoreTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildAction(
            icon: Icons.add_rounded,
            label: 'Income',
            isDark: isDark,
            onTap: onPayTap,
          ),
          _buildAction(
            icon: Icons.receipt_long_rounded,
            label: 'Expense',
            isDark: isDark,
            onTap: onScanTap,
          ),
          _buildAction(
            icon: Icons.subscriptions_outlined,
            label: 'Subs',
            isDark: isDark,
            onTap: onBillsTap,
          ),
          _buildAction(
            icon: Icons.category_outlined,
            label: 'Category',
            isDark: isDark,
            onTap: onMoreTap,
          ),
        ],
      ),
    );
  }

  Widget _buildAction({
    required IconData icon,
    required String label,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.white,
              border: isDark
                  ? null
                  : Border.all(
                      color: AppColors.lightOutline.withValues(alpha: 0.5),
                    ),
            ),
            child: Icon(
              icon,
              color: AppColors.primary,
              size: 24,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.6)
                  : AppColors.textLightSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

