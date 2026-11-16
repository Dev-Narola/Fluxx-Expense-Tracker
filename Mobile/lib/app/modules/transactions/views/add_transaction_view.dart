import 'dart:io';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:flux/app/core/widgets/icons/category_icon.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/core/constants/colors.dart';

import '../controllers/add_transaction_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

class AddExpenseScreen extends GetView<AddTransactionController> {
  const AddExpenseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: FullScreenAppBar(
        title: controller.isEditMode.value ? 'Edit Expense' : 'Add Expense',
      ),
      body: Obx(() {
        if (controller.isInitializing.value) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(color: AppColors.primary),
                const SizedBox(height: 16),
                Text(
                  'Loading expense details...',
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

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              _buildAmountInput(isDark),
              const SizedBox(height: 32),
              _buildSectionLabel('CATEGORY', isDark),
              const SizedBox(height: 12),
              _buildCategoryGrid(isDark),
              const SizedBox(height: 32),
              WalletPicker(selected: controller.walletId),
              _buildSectionLabel('PAYMENT METHOD', isDark),
              const SizedBox(height: 12),
              _buildPaymentMethodSelector(isDark),
              const SizedBox(height: 32),
              _buildSectionLabel('DETAILS', isDark),
              const SizedBox(height: 12),
              _buildDetailsSection(isDark, context),
              const SizedBox(height: 32),
              _buildSaveButton(),
              const SizedBox(height: 40),
            ],
          ),
        );
      }),
    );
  }

  // ── Amount Input ────────────────────────────────────────
  Widget _buildAmountInput(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ENTER AMOUNT',
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.5,
          ),
        ),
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
                controller: controller.amountController,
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
                    color: isDark
                        ? AppColors.textDarkSecondary.withValues(alpha: 0.3)
                        : AppColors.textLightSecondary.withValues(alpha: 0.3),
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

  // ── Section Label ───────────────────────────────────────
  Widget _buildSectionLabel(String label, bool isDark) {
    return Text(
      label,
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

  // ── Category Grid ───────────────────────────────────────
  Widget _buildCategoryGrid(bool isDark) {
    return Obx(() {
      if (controller.budgetController.isLoading.value) {
        return const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        );
      }

      if (controller.budgetController.categories.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.darkSurfaceContainer
                : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Center(
            child: Text(
              'No categories available',
              style: GoogleFonts.plusJakartaSans(
                color: isDark
                    ? AppColors.textDarkSecondary
                    : AppColors.textLightSecondary,
              ),
            ),
          ),
        );
      }

      final categories = controller.budgetController.categories;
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
                if (cat == null || (cat['id'] == null && cat['_id'] == null)) {
                  return const SizedBox.shrink();
                }
                final catId = (cat['id'] ?? cat['_id']).toString();
                final isSelected = controller.selectedCategoryId.value == catId;
                final catName = cat['name'] as String? ?? 'Other';
                final catIcon = cat['icon'] as String?;

                return GestureDetector(
                  onTap: () => controller.selectCategory(catId),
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
                                ? AppColors.darkSurfaceContainer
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
                        CategoryIcon(
                          catIcon,
                          color: isSelected
                                ? AppColors.onPrimary
                                : (isDark
                                      ? AppColors.textDarkPrimary
                                      : AppColors.textLightPrimary),
                        ),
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
                  Icon(
                    controller.isCategoriesExpanded.value
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    controller.isCategoriesExpanded.value
                        ? 'Show Less'
                        : 'Show All (${categories.length})',
                    style: GoogleFonts.plusJakartaSans(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    });
  }

  // ── Payment Method ──────────────────────────────────────
  Widget _buildPaymentMethodSelector(bool isDark) {
    final methods = [
      {
        'key': 'upi',
        'label': 'UPI',
        'subtitle': 'GPay, PhonePe, Paytm',
        'icon': Icons.account_balance_wallet_outlined,
      },
      {
        'key': 'card',
        'label': 'Card',
        'subtitle': 'Debit or credit',
        'icon': Icons.credit_card_rounded,
      },
      {
        'key': 'cash',
        'label': 'Cash',
        'subtitle': 'Physical',
        'icon': Icons.payments_outlined,
      },
      {
        'key': 'netbanking',
        'label': 'Net banking',
        'subtitle': 'Bank transfer',
        'icon': Icons.account_balance_outlined,
      },
    ];

    return Column(
      children: methods.map((method) {
        return Obx(() {
          final isSelected =
              controller.selectedPaymentMethod.value == method['key'];
          return GestureDetector(
            onTap: () => controller.setPaymentMethod(method['key'] as String),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurfaceContainer
                    : AppColors.lightSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? AppColors.primary
                      : (isDark
                            ? AppColors.darkOutline.withValues(alpha: 0.2)
                            : AppColors.lightOutline.withValues(alpha: 0.3)),
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected
                          ? AppColors.primary.withValues(alpha: 0.15)
                          : (isDark
                                ? AppColors.darkSurfaceContainerHigh
                                : AppColors.lightSurfaceContainer),
                    ),
                    child: Icon(
                      method['icon'] as IconData,
                      color: isSelected
                          ? AppColors.primary
                          : (isDark
                                ? AppColors.textDarkSecondary
                                : AppColors.textLightSecondary),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        method['label'] as String,
                        style: GoogleFonts.plusJakartaSans(
                          color: isDark
                              ? AppColors.textDarkPrimary
                              : AppColors.textLightPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        method['subtitle'] as String,
                        style: GoogleFonts.plusJakartaSans(
                          color: isDark
                              ? AppColors.textDarkSecondary
                              : AppColors.textLightSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (isSelected)
                    Container(
                      width: 24,
                      height: 24,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primary,
                      ),
                      child: const Icon(
                        Icons.check,
                        color: AppColors.onPrimary,
                        size: 14,
                      ),
                    ),
                ],
              ),
            ),
          );
        });
      }).toList(),
    );
  }

  // ── Details Section ─────────────────────────────────────
  Widget _buildDetailsSection(bool isDark, BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
        border: isDark
            ? null
            : Border.all(color: AppColors.lightOutline.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          _buildDetailField(
            label: 'Merchant / Title',
            fieldController: controller.titleController,
            hint: 'E.g., Starbucks Coffee',
            isDark: isDark,
          ),
          Divider(
            color: isDark
                ? AppColors.darkOutline.withValues(alpha: 0.3)
                : AppColors.lightOutline,
            height: 32,
          ),
          _buildDetailField(
            label: 'Notes',
            fieldController: controller.notesController,
            hint: 'Add a note...',
            isDark: isDark,
          ),
          Divider(
            color: isDark
                ? AppColors.darkOutline.withValues(alpha: 0.3)
                : AppColors.lightOutline,
            height: 32,
          ),
          _buildDateRow(isDark, context),
          Divider(
            color: isDark
                ? AppColors.darkOutline.withValues(alpha: 0.3)
                : AppColors.lightOutline,
            height: 32,
          ),
          _buildRecurringToggle(isDark),
          Divider(
            color: isDark
                ? AppColors.darkOutline.withValues(alpha: 0.3)
                : AppColors.lightOutline,
            height: 32,
          ),
          _buildBillAttachment(isDark, context),
        ],
      ),
    );
  }

  Widget _buildDetailField({
    required String label,
    required TextEditingController fieldController,
    required String hint,
    required bool isDark,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: fieldController,
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.textDarkPrimary
                : AppColors.textLightPrimary,
            fontSize: 15,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkSecondary.withValues(alpha: 0.5)
                  : AppColors.textLightSecondary.withValues(alpha: 0.5),
              fontSize: 15,
            ),
            border: InputBorder.none,
            contentPadding: EdgeInsets.zero,
            isDense: true,
          ),
        ),
      ],
    );
  }

  Widget _buildDateRow(bool isDark, BuildContext context) {
    return GestureDetector(
      onTap: () => controller.selectDate(context),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Date',
                style: GoogleFonts.plusJakartaSans(
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 6),
              Obx(
                () => Text(
                  DateFormat(
                    'dd MMM yyyy',
                  ).format(controller.selectedDate.value),
                  style: GoogleFonts.plusJakartaSans(
                    color: isDark
                        ? AppColors.textDarkPrimary
                        : AppColors.textLightPrimary,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          Icon(
            Icons.calendar_today_rounded,
            color: AppColors.primary,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildRecurringToggle(bool isDark) {
    const cycles = {'daily': 'Daily', 'weekly': 'Weekly', 'monthly': 'Monthly', 'yearly': 'Yearly'};
    return Obx(
      () => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Recurring',
                style: GoogleFonts.plusJakartaSans(
                  color: isDark
                      ? AppColors.textDarkSecondary
                      : AppColors.textLightSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                controller.isRecurring.value
                    ? 'Repeats ${cycles[controller.recurrenceCycle.value]!.toLowerCase()}'
                    : 'One-time expense',
                style: GoogleFonts.plusJakartaSans(
                  color: isDark
                      ? AppColors.textDarkPrimary
                      : AppColors.textLightPrimary,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          Switch(
            value: controller.isRecurring.value,
            onChanged: controller.toggleRecurring,
            activeThumbColor: AppColors.primary,
            activeTrackColor: AppColors.primary.withValues(alpha: 0.3),
          ),
        ],
      ),
      if (controller.isRecurring.value) ...[
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: cycles.entries.map((e) {
            final selected = controller.recurrenceCycle.value == e.key;
            return ChoiceChip(
              label: Text(e.value),
              selected: selected,
              onSelected: (_) => controller.setRecurrenceCycle(e.key),
              selectedColor: AppColors.primary.withValues(alpha: 0.25),
              labelStyle: TextStyle(
                color: selected
                    ? AppColors.primary
                    : (isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary),
                fontWeight: FontWeight.w600,
              ),
            );
          }).toList(),
        ),
      ],
        ],
      ),
    );
  }

  // ── Bill Attachment ─────────────────────────────────────
  Widget _buildBillAttachment(bool isDark, BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Attach Bill',
              style: GoogleFonts.plusJakartaSans(
                color: isDark
                    ? AppColors.textDarkSecondary
                    : AppColors.textLightSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            Obx(() {
              if (controller.localImagePath.value != null ||
                  controller.existingBillUrl.value != null) {
                return GestureDetector(
                  onTap: controller.removeBill,
                  child: Text(
                    'Remove',
                    style: GoogleFonts.plusJakartaSans(
                      color: AppColors.error,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            }),
          ],
        ),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: () => _showImagePicker(context),
          child: Obx(() {
            final hasImage =
                controller.localImagePath.value != null ||
                controller.existingBillUrl.value != null;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: double.infinity,
              height: hasImage ? 180 : 100,
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurfaceContainerHigh
                    : AppColors.lightSurfaceContainer,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark
                      ? AppColors.darkOutline.withValues(alpha: 0.3)
                      : AppColors.lightOutline.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: controller.localImagePath.value != null
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(
                          File(controller.localImagePath.value!),
                          fit: BoxFit.cover,
                        ),
                        _buildChangeHint(),
                      ],
                    )
                  : controller.existingBillUrl.value != null
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          controller.existingBillUrl.value!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _buildPlaceholder(
                            isDark,
                            'Current bill attached',
                          ),
                        ),
                        _buildChangeHint(),
                      ],
                    )
                  : _buildCaptureHint(isDark),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildChangeHint() {
    return Positioned(
      bottom: 8,
      right: 8,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'Tap to change',
          style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 11),
        ),
      ),
    );
  }

  Widget _buildPlaceholder(bool isDark, String text) {
    return Container(
      color: isDark
          ? AppColors.darkSurfaceContainer
          : AppColors.lightSurfaceContainer,
      alignment: Alignment.center,
      child: Text(
        text,
        style: GoogleFonts.plusJakartaSans(
          color: isDark
              ? AppColors.textDarkSecondary
              : AppColors.textLightSecondary,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _buildCaptureHint(bool isDark) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.add_a_photo_outlined, color: AppColors.primary, size: 28),
        const SizedBox(height: 8),
        Text(
          'Tap to capture or upload',
          style: GoogleFonts.plusJakartaSans(
            color: isDark
                ? AppColors.textDarkSecondary
                : AppColors.textLightSecondary,
            fontSize: 13,
          ),
        ),
      ],
    );
  }


  // ── Save Button ─────────────────────────────────────────
  Widget _buildSaveButton() {
    return Obx(
      () => AppButton(
        label: controller.isEditMode.value ? 'UPDATE EXPENSE' : 'SAVE EXPENSE',
        onPressed: controller.transactionsController.isLoading.value
            ? null
            : controller.saveExpense,
        isLoading: controller.transactionsController.isLoading.value,
      ),
    );
  }

  // ── Actions ─────────────────────────────────────────────
  void _showImagePicker(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark
          ? AppColors.darkSurfaceContainer
          : AppColors.lightSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkOutline
                      : AppColors.lightOutline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Attach Bill',
                style: GoogleFonts.manrope(
                  color: isDark
                      ? AppColors.textDarkPrimary
                      : AppColors.textLightPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: _buildPickerIcon(Icons.camera_alt_rounded),
                title: _buildPickerTitle('Take Photo', isDark),
                subtitle: _buildPickerSubtitle(
                  'Use your camera to capture a bill',
                  isDark,
                ),
                onTap: () {
                  Get.back();
                  controller.pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: _buildPickerIcon(Icons.photo_library_rounded),
                title: _buildPickerTitle('Choose from Gallery', isDark),
                subtitle: _buildPickerSubtitle(
                  'Select an existing photo',
                  isDark,
                ),
                onTap: () {
                  Get.back();
                  controller.pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPickerIcon(IconData icon) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primary.withValues(alpha: 0.12),
      ),
      child: Icon(icon, color: AppColors.primary),
    );
  }

  Widget _buildPickerTitle(String title, bool isDark) {
    return Text(
      title,
      style: GoogleFonts.plusJakartaSans(
        color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildPickerSubtitle(String subtitle, bool isDark) {
    return Text(
      subtitle,
      style: GoogleFonts.plusJakartaSans(
        color: isDark
            ? AppColors.textDarkSecondary
            : AppColors.textLightSecondary,
        fontSize: 12,
      ),
    );
  }
}
