import 'package:flutter/material.dart';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:flux/app/core/widgets/icons/category_icon.dart';
import 'widgets/subscription_options.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/core/constants/colors.dart';

import '../controllers/edit_subscription_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

class EditSubscriptionScreen extends GetView<EditSubscriptionController> {
  const EditSubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Update Ledger Entry'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
              _buildAmountInput(isDark),
              const SizedBox(height: 32),
              _buildSectionTitle("SERVICE NAME", isDark),
              const SizedBox(height: 12),
              _buildTextField(controller.nameCtrl, "e.g. Netflix, iCloud, Gym", isDark),
              const SizedBox(height: 32),
              _buildSectionTitle("CATEGORY", isDark),
              const SizedBox(height: 12),
              _buildCategoryGrid(isDark),
              const SizedBox(height: 32),
              _buildSectionTitle("BILLING SCHEDULE", isDark),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildCycleDropdown(isDark)),
                  const SizedBox(width: 16),
                  Expanded(child: _buildDatePicker(context, isDark)),
                ],
              ),
              Obx(() => controller.billingCycle.value == 'CUSTOM' 
                ? Column(
                    children: [
                      const SizedBox(height: 16),
                      _buildCustomCycleInputs(isDark),
                    ],
                  )
                : const SizedBox.shrink()
              ),
              const SizedBox(height: 32),
              _buildToggleRow(
                "Auto-deduct from balance",
                isDark,
              ),
              const SizedBox(height: 16),
              Obx(() => controller.autoDeduct.value
                  ? Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: WalletPicker(selected: controller.walletId, label: 'Pays from'),
                    )
                  : const SizedBox.shrink()),
              SubscriptionOptions(
                isTrial: controller.isTrial,
                trialEndDate: controller.trialEndDate,
                reminderDays: controller.reminderDays,
                isDark: isDark,
              ),
              const SizedBox(height: 32),
              _buildSectionTitle("NOTES", isDark),
              const SizedBox(height: 12),
              _buildTextField(
                controller.notesCtrl,
                "Plan details, billing account...",
                isDark,
                maxLines: 3,
              ),
              const SizedBox(height: 40),
              _buildSaveButton(),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, bool isDark) {
    return Text(
      title,
      style: GoogleFonts.plusJakartaSans(
        color: isDark
            ? AppColors.textDarkSecondary
            : AppColors.textLightSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildAmountInput(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('ENTER AMOUNT', isDark),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              Get.find<SettingsService>().symbol,
              style: GoogleFonts.dmMono(
                color: AppColors.primary,
                fontSize: 48,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller.amountCtrl,
                enableInteractiveSelection: false, // S2: no copy/paste of amounts
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                ],
                style: GoogleFonts.dmMono(
                  color: isDark
                      ? AppColors.textDarkPrimary
                      : AppColors.textLightPrimary,
                  fontSize: 48,
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: '0.00',
                  hintStyle: GoogleFonts.dmMono(
                    color:
                        (isDark
                                ? AppColors.textDarkSecondary
                                : AppColors.textLightSecondary)
                            .withValues(alpha: 0.3),
                    fontSize: 48,
                    fontWeight: FontWeight.w500,
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          height: 3,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField(
    TextEditingController ctrl,
    String hint,
    bool isDark, {
    int maxLines = 1,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: (isDark ? AppColors.darkOutline : AppColors.lightOutline)
              .withValues(alpha: 0.5),
        ),
      ),
      child: TextField(
        controller: ctrl,
        maxLines: maxLines,
        style: GoogleFonts.plusJakartaSans(
          color: isDark
              ? AppColors.textDarkPrimary
              : AppColors.textLightPrimary,
          fontSize: 15,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.plusJakartaSans(
            color:
                (isDark
                        ? AppColors.textDarkSecondary
                        : AppColors.textLightSecondary)
                    .withValues(alpha: 0.5),
            fontSize: 15,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryGrid(bool isDark) {
    return Obx(() {
      if (controller.categoryController.isLoading.value) {
        return const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        );
      }

      final categories = controller.categoryController.categories;
      final displayedCategories = controller.isCategoriesExpanded.value
          ? categories
          : categories.take(3).toList();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: displayedCategories.map<Widget>((cat) {
                final catId = (cat['id'] ?? cat['_id']).toString();
                final isSelected = controller.selectedCategoryId.value == catId;
                final catName = cat['name'] as String? ?? 'Other';
                final catIcon = cat['icon'] as String?;

                return GestureDetector(
                  onTap: () => controller.setSelectedCategory(catId),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : (isDark
                                ? AppColors.darkSurface
                                : AppColors.lightSurface),
                      borderRadius: BorderRadius.circular(16),
                      border: isSelected
                          ? null
                          : Border.all(
                              color: isDark
                                  ? AppColors.darkOutline.withValues(alpha: 0.3)
                                  : AppColors.lightOutline.withValues(alpha: 0.5),
                            ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CategoryIcon(catIcon, color: isSelected ? AppColors.onPrimary : null),
                        const SizedBox(width: 8),
                        Text(
                          catName,
                          style: GoogleFonts.plusJakartaSans(
                            color: isSelected
                                ? AppColors.onPrimary
                                : (isDark
                                      ? AppColors.textDarkPrimary
                                      : AppColors.textLightPrimary),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          if (categories.length > 3) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: controller.toggleCategoriesExpanded,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Obx(() => Icon(
                    controller.isCategoriesExpanded.value
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppColors.primary,
                    size: 20,
                  )),
                  const SizedBox(width: 4),
                  Obx(() => Text(
                    controller.isCategoriesExpanded.value
                        ? 'Show Less'
                        : 'Show All (${categories.length})',
                    style: GoogleFonts.plusJakartaSans(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  )),
                ],
              ),
            ),
          ],
        ],
      );
    });
  }

  Widget _buildCycleDropdown(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: (isDark ? AppColors.darkOutline : AppColors.lightOutline)
              .withValues(alpha: 0.5),
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: Obx(() => DropdownButton<String>(
          value: controller.billingCycle.value,
          dropdownColor: isDark
              ? AppColors.darkSurface
              : AppColors.lightSurface,
          isExpanded: true,
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.textDarkPrimary
                : AppColors.textLightPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          onChanged: (v) => controller.setBillingCycle(v!),
          items: controller.cycles
              .map(
                (c) => DropdownMenuItem(
                  value: c['value'],
                  child: Text(c['label']!),
                ),
              )
              .toList(),
        )),
      ),
    );
  }

  Widget _buildCustomCycleInputs(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "REPEAT EVERY",
            style: GoogleFonts.plusJakartaSans(
              color: AppColors.primary,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurface
                        : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TextField(
                    controller: controller.customIntervalCtrl,
                    enableInteractiveSelection: false, // S2: no copy/paste of amounts
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.dmMono(
                      color: isDark
                          ? AppColors.textDarkPrimary
                          : AppColors.textLightPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurface
                        : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: Obx(() => DropdownButton<String>(
                      value: controller.customUnit.value,
                      dropdownColor: isDark
                          ? AppColors.darkSurface
                          : AppColors.lightSurface,
                      isExpanded: true,
                      style: GoogleFonts.plusJakartaSans(
                        color: isDark
                            ? AppColors.textDarkPrimary
                            : AppColors.textLightPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      onChanged: (v) => controller.setCustomUnit(v!),
                      items: const [
                        DropdownMenuItem(value: 'DAYS', child: Text('Days')),
                        DropdownMenuItem(value: 'WEEKS', child: Text('Weeks')),
                        DropdownMenuItem(
                          value: 'MONTHS',
                          child: Text('Months'),
                        ),
                      ],
                    )),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDatePicker(BuildContext context, bool isDark) {
    return GestureDetector(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: controller.startDate.value,
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
          builder: (context, child) {
            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: AppColors.primary,
                  onPrimary: AppColors.onPrimary,
                ),
              ),
              child: child!,
            );
          },
        );
        if (picked != null) controller.setStartDate(picked);
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: (isDark ? AppColors.darkOutline : AppColors.lightOutline)
                .withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              size: 18,
              color: AppColors.primary,
            ),
            const SizedBox(width: 10),
            Obx(() => Text(
              DateFormat('dd MMM').format(controller.startDate.value),
              style: GoogleFonts.plusJakartaSans(
                color: isDark
                    ? AppColors.textDarkPrimary
                    : AppColors.textLightPrimary,
                fontSize: 15,
              ),
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleRow(
    String label,
    bool isDark,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.textDarkPrimary
                : AppColors.textLightPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        Obx(() => Switch(
          value: controller.autoDeduct.value,
          onChanged: controller.setAutoDeduct,
          activeThumbColor: AppColors.primary,
          activeTrackColor: AppColors.primary.withValues(alpha: 0.3),
        )),
      ],
    );
  }

  Widget _buildSaveButton() {
    return Obx(
      () => AppButton(
        label: 'UPDATE LEDGER',
        onPressed: controller.subscriptionController.isLoading.value ? null : controller.submit,
        isLoading: controller.subscriptionController.isLoading.value,
      ),
    );
  }
}
