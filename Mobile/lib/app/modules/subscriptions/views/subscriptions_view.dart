import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/app/core/constants/colors.dart';

import '../../dashboard/views/widgets/subscription_burn_section.dart';
import '../controllers/subscriptions_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/core/utils/money_format.dart';

class SubscriptionListScreen extends GetView<SubscriptionsController> {
  const SubscriptionListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Subscriptions'),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: controller.fetchAll,
          color: AppColors.primary,
          backgroundColor: isDark
              ? AppColors.darkSurface
              : AppColors.lightSurface,
          child: Obx(() {
            if (controller.isLoading.value &&
                controller.subscriptions.isEmpty) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }

            return CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                // ── Monthly Burn Summary ──────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 24),
                    child: _buildBurnSummary(controller, isDark),
                  ),
                ),

                // ── Manage / Add New ──────────────────────────────
                SliverToBoxAdapter(child: _buildManageRow(isDark)),

                // ── Most expensive (E3) ───────────────────────────
                if (controller.mostExpensive.value != null)
                  SliverToBoxAdapter(
                    child: _buildMostExpensive(controller.mostExpensive.value!, isDark),
                  ),

                // ── Due this week (E3) ────────────────────────────
                if (controller.dueThisWeek.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                      child: Text(
                        "Due this week",
                        style: GoogleFonts.manrope(
                          color: isDark
                              ? AppColors.textDarkPrimary
                              : AppColors.textLightPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _buildDueSoonItem(
                        controller.dueThisWeek[index],
                        isDark,
                      ),
                      childCount: controller.dueThisWeek.length,
                    ),
                  ),
                ],

                // ── Active Subscriptions ──────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
                    child: Text(
                      "All Subscriptions",
                      style: GoogleFonts.manrope(
                        color: isDark
                            ? AppColors.textDarkPrimary
                            : AppColors.textLightPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                controller.subscriptions.isEmpty
                    ? SliverToBoxAdapter(child: _buildEmptyState(isDark))
                    : SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => _buildSubscriptionItem(
                            controller.subscriptions[index],
                            isDark,
                          ),
                          childCount: controller.subscriptions.length,
                        ),
                      ),

                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _buildBurnSummary(SubscriptionController controller, bool isDark) {
    return SubscriptionBurnSection(
      monthlyBurn: controller.monthlyBurn.value,
      annualProjection: controller.annualProjection.value,
      activeCount: controller.activeCount.value,
      onTap: () {}, // No-op since we are already here
    );
  }

  Widget _buildManageRow(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Manage",
            style: GoogleFonts.manrope(
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () => Get.toNamed(Routes.ADD_SUBSCRIPTION),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color:
                      (isDark ? AppColors.darkOutline : AppColors.lightOutline)
                          .withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      color: AppColors.primary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Add New Service",
                          style: GoogleFonts.manrope(
                            color: isDark
                                ? AppColors.textDarkPrimary
                                : AppColors.textLightPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          "Automate tracking for new subs",
                          style: GoogleFonts.plusJakartaSans(
                            color: isDark
                                ? AppColors.textDarkSecondary
                                : AppColors.textLightSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textLightSecondary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDueSoonItem(dynamic sub, bool isDark) {
    final rawDate = sub['next_billing_date'] as String?;
    if (rawDate == null) return const SizedBox.shrink();
    final nextDate = DateTime.parse(rawDate);
    final isToday =
        DateFormat('yyyy-MM-dd').format(nextDate) ==
        DateFormat('yyyy-MM-dd').format(DateTime.now());

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isToday
            ? AppColors.primary.withValues(alpha: 0.05)
            : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isToday
              ? AppColors.primary.withValues(alpha: 0.3)
              : (isDark ? AppColors.darkOutline : AppColors.lightOutline)
                    .withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          _buildLogo(sub['name'], isDark),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sub['name'],
                  style: GoogleFonts.manrope(
                    color: isDark
                        ? AppColors.textDarkPrimary
                        : AppColors.textLightPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  "${isToday ? 'Due Today' : 'Due ${DateFormat('dd MMM').format(nextDate)}'} • ${Get.find<SettingsService>().symbol}${sub['amount']}",
                  style: GoogleFonts.plusJakartaSans(
                    color: isToday
                        ? AppColors.primary
                        : (isDark
                              ? AppColors.textDarkSecondary
                              : AppColors.textLightSecondary),
                    fontSize: 13,
                    fontWeight: isToday ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.notifications_active_outlined,
            color: AppColors.primary,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionItem(dynamic sub, bool isDark) {
    return GestureDetector(
      onTap: () =>
          Get.toNamed(Routes.SUBSCRIPTION_DETAIL, arguments: sub['_id']),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: (isDark ? AppColors.darkOutline : AppColors.lightOutline)
                .withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            _buildLogo(sub['name'], isDark),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sub['name'],
                    style: GoogleFonts.manrope(
                      color: isDark
                          ? AppColors.textDarkPrimary
                          : AppColors.textLightPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    _statusLine(sub),
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark
                          ? AppColors.textDarkSecondary
                          : AppColors.textLightSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  "${Get.find<SettingsService>().symbol}${sub['amount']}",
                  style: GoogleFonts.dmMono(
                    color: isDark
                        ? AppColors.textDarkPrimary
                        : AppColors.textLightPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  sub['next_billing_date'] != null
                      ? "Next: ${DateFormat('dd MMM').format(DateTime.parse(sub['next_billing_date'] as String))}"
                      : 'Next: —',
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textLightSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// "Monthly • Free trial until 12 Nov", "Monthly • Paused", or the notes.
  String _statusLine(dynamic sub) {
    final cycle = (sub['cycle']?.toString().split('.').last ?? 'monthly').capitalizeFirst;
    final status = sub['status']?.toString();
    final trialEnd = DateTime.tryParse(sub['trial_end_date']?.toString() ?? '');
    final String detail;
    if (status == 'trial') {
      detail = trialEnd == null ? 'Free trial' : 'Free trial until ${DateFormat('dd MMM').format(trialEnd.toLocal())}';
    } else if (status == 'paused') {
      detail = 'Paused';
    } else if (status == 'cancelled') {
      detail = 'Cancelled';
    } else {
      final notes = sub['notes']?.toString() ?? '';
      detail = notes.isEmpty ? 'Active' : notes;
    }
    return '$cycle • $detail';
  }

  Widget _buildMostExpensive(Map<String, dynamic> top, bool isDark) {
    final symbol = Get.find<SettingsService>().symbol;
    final monthly = (top['monthly_cost'] as num?)?.toDouble() ?? 0;
    return GestureDetector(
      onTap: () => Get.toNamed(Routes.SUBSCRIPTION_DETAIL, arguments: top['id']),
      child: Container(
        margin: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.trending_up_rounded, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MOST EXPENSIVE',
                    style: GoogleFonts.plusJakartaSans(
                      color: AppColors.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    top['name']?.toString() ?? '',
                    style: GoogleFonts.manrope(
                      color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '$symbol${moneyFormat('#,##,##0').format(monthly)}/mo',
              style: GoogleFonts.dmMono(
                color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogo(String name, bool isDark) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurfaceContainer
            : AppColors.lightSurfaceContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Center(
        child: Text(
          name[0].toUpperCase(),
          style: GoogleFonts.manrope(
            color: AppColors.primary,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 64),
        child: Column(
          children: [
            Icon(
              Icons.subscriptions_outlined,
              size: 64,
              color: (isDark ? AppColors.darkOutline : AppColors.lightOutline)
                  .withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              "No active subscriptions",
              style: GoogleFonts.manrope(
                color: isDark
                    ? AppColors.textDarkSecondary
                    : AppColors.textLightSecondary,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

