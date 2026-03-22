import 'package:flutter/material.dart';
import '../../core/constants/colors.dart';
import '../../core/constants/dimens.dart';
import '../../core/constants/typography.dart';
import 'flux_card.dart';

class LedgerItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final double amount;
  final bool isCredit;
  final Widget icon;
  final VoidCallback? onTap;

  const LedgerItem({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.isCredit,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final amountColor = isCredit ? AppColors.success : AppColors.textPrimary;
    final prefix = isCredit ? '+' : '-';

    return FluxCard(
      padding: const EdgeInsets.all(AppDimens.md),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppDimens.sm),
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              shape: BoxShape.circle,
            ),
            child: icon,
          ),
          const SizedBox(width: AppDimens.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppDimens.sm),
          Text(
            '$prefix ₹${amount.toStringAsFixed(2)}',
            style: AppTypography.titleMedium.copyWith(
              color: amountColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
