import 'package:flutter/material.dart';
import 'package:flux/app/modules/budget/controllers/budget_controller.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/app/core/constants/colors.dart';

import '../controllers/subscriptions_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

class SubscriptionDetailScreen extends GetView<SubscriptionsController> {
  const SubscriptionDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final subId = Get.arguments as String?;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Map<String, dynamic>? sub = controller.subscriptions.firstWhere(
      (s) => s['_id'] == subId,
      orElse: () => null,
    );

    if (sub == null) {
      return Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
        appBar: const FullScreenAppBar(title: 'Subscription'),
        body: Center(
          child: Text(
            "Subscription not found",
            style: GoogleFonts.manrope(color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Subscription'),
      body: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header Section ───────────────────────────
              Center(
                child: Column(
                  children: [
                    const SizedBox(height: 16),
                    _buildBigLogo(sub['name'], isDark),
                    const SizedBox(height: 24),
                    Text(
                      sub['name'],
                      style: GoogleFonts.manrope(
                        color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      sub['notes'] ?? 'Active Plan',
                      style: GoogleFonts.plusJakartaSans(
                        color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: 180,
                      child: AppOutlineButton(
                        label: 'Edit Subscription',
                        onPressed: () => Get.toNamed(
                          Routes.EDIT_SUBSCRIPTION,
                          arguments: sub['_id'],
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),

              // ── Ledger Details Section ───────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  "Ledger Details",
                  style: GoogleFonts.manrope(
                    color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: (isDark ? AppColors.darkOutline : AppColors.lightOutline).withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  children: [
                    _buildDetailRow("Started", DateFormat('MMMM d, yyyy').format(DateTime.parse(sub['start_date'])), isDark),
                    _buildDivider(isDark),
                    _buildDetailRow("Billing cycle", sub['cycle'].toString().split('.').last.capitalizeFirst!, isDark),
                    _buildDivider(isDark),
                    _buildDetailRow("Auto-deduct", sub['auto_deduct'] == true ? "Enabled" : "Disabled", isDark),
                    _buildDivider(isDark),
                    _buildDetailRow("Status", _statusLabel(sub), isDark),
                    _buildDivider(isDark),
                    _buildDetailRow("Category", _categoryName(sub['category_id']), isDark),
                    _buildDivider(isDark),
                    _buildDetailRow(
                      "Next billing", 
                      DateFormat('dd MMM, yyyy').format(DateTime.parse(sub['next_billing_date'])), 
                      isDark,
                      valueColor: AppColors.primary,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // ── Investment Summary ────────────────────────
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurfaceContainer,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Yearly cost",
                      style: GoogleFonts.plusJakartaSans(
                        color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      "${Get.find<SettingsService>().symbol}${NumberFormat("#,##0").format(_yearlyCost(sub))}",
                      style: GoogleFonts.dmMono(
                        color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // ── Delete Button ─────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _buildDeleteButton(
                  () => _showDeleteConfirmation(context, controller, sub['_id']),
                ),
              ),

              const SizedBox(height: 48),
            ],
          ),
        ),
    );
  }

  String _statusLabel(Map<String, dynamic> sub) {
    final status = sub['status']?.toString() ?? 'active';
    if (status == 'trial') {
      final end = DateTime.tryParse(sub['trial_end_date']?.toString() ?? '');
      return end == null ? 'Free trial' : 'Free trial until ${DateFormat('dd MMM yyyy').format(end.toLocal())}';
    }
    return status.capitalizeFirst ?? status;
  }

  String _categoryName(dynamic categoryId) {
    if (categoryId == null || !Get.isRegistered<BudgetController>()) return '—';
    final match = Get.find<BudgetController>().categories.firstWhereOrNull(
      (c) => (c['_id'] ?? c['id']).toString() == categoryId.toString(),
    );
    return match?['name']?.toString() ?? '—';
  }

  Widget _buildBigLogo(String name, bool isDark) {
    return Container(
      width: 100,
      height: 100,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurfaceContainer,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: (isDark ? AppColors.darkOutline : AppColors.lightOutline).withValues(alpha: 0.5),
          width: 2,
        ),
      ),
      child: Center(
        child: Text(
          name[0].toUpperCase(),
          style: GoogleFonts.manrope(
            color: AppColors.primary,
            fontSize: 48,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, bool isDark, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.manrope(
              color: valueColor ?? (isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Divider(
        color: (isDark ? AppColors.darkOutline : AppColors.lightOutline).withValues(alpha: 0.3),
        height: 1,
      ),
    );
  }

  Widget _buildDeleteButton(VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      child: AppDangerButton(
        label: 'DELETE SUBSCRIPTION',
        onPressed: onTap,
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context, SubscriptionController controller, String id) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Get.dialog(
      Dialog(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.error,
                  size: 32,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                "Delete Subscription?",
                style: GoogleFonts.manrope(
                  color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                "This action will permanently remove the subscription from your ledger. This cannot be undone.",
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: AppOutlineButton(
                        label: 'CANCEL',
                        onPressed: () => Get.back(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: AppDangerButton(
                        label: 'DELETE',
                        onPressed: () {
                          Get.back();
                          controller.deleteSubscription(id);
                          Get.back();
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static double _yearlyCost(Map<String, dynamic> sub) {
    final amount = (sub['amount'] as num?)?.toDouble() ?? 0;
    final cycleDays = (sub['cycle_days'] as num?)?.toInt() ?? 0;
    switch (sub['cycle'].toString().split('.').last) {
      case 'weekly':
        return amount * 52;
      case 'yearly':
        return amount;
      case 'custom':
        return cycleDays > 0 ? amount * 365 / cycleDays : 0;
      default:
        return amount * 12;
    }
  }
}
