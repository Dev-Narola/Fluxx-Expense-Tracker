import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/core/constants/colors.dart';

import '../controllers/add_income_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

class AddIncomeScreen extends GetView<AddIncomeController> {
  const AddIncomeScreen({super.key});

  final List<Map<String, String>> incomeSources = const [
    {'name': 'Salary', 'icon': '💰'},
    {'name': 'Freelance', 'icon': '💻'},
    {'name': 'Bonus', 'icon': '🎁'},
    {'name': 'Investment', 'icon': '📈'},
    {'name': 'Gift', 'icon': '🧧'},
    {'name': 'Other', 'icon': '📦'},
  ];

  final List<Map<String, dynamic>> transactionTypes = const [
    {'id': 'upi', 'label': 'UPI / GPay', 'icon': Icons.contactless_outlined},
    {'id': 'cash', 'label': 'Cash', 'icon': Icons.payments_outlined},
    {
      'id': 'bank',
      'label': 'Net Banking',
      'icon': Icons.account_balance_outlined,
    },
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Add Income'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 32),
            _buildAmountInput(isDark),
            const SizedBox(height: 40),
            _buildSectionLabel('SOURCE', isDark),
            const SizedBox(height: 16),
            _buildSourceGrid(isDark),
            const SizedBox(height: 32),
            _buildSectionLabel('TRANSACTION TYPE', isDark),
            const SizedBox(height: 16),
            _buildTransactionTypeGrid(isDark),
            const SizedBox(height: 32),
            _buildSectionLabel('DETAILS', isDark),
            const SizedBox(height: 16),
            _buildDetailsCard(context, isDark),
            const SizedBox(height: 40),
            _buildSaveButton(),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildAmountInput(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Center(
          child: Text(
            'ENTRY AMOUNT',
            style: GoogleFonts.spaceGrotesk(
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w500,
              letterSpacing: 2.0,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              Get.find<SettingsService>().symbol,
              style: GoogleFonts.dmMono(
                color: AppColors.primary,
                fontSize: 36,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              flex: 2,
              child: TextField(
                controller: controller.amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textAlign: TextAlign.center,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                ],
                style: GoogleFonts.dmMono(
                  color: isDark
                      ? AppColors.textDarkPrimary
                      : AppColors.textLightPrimary,
                  fontSize: 64,
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: '0.00',
                  hintStyle: GoogleFonts.dmMono(
                    color:
                        (isDark
                                ? AppColors.textDarkSecondary
                                : AppColors.textLightSecondary)
                            .withValues(alpha: 0.1),
                    fontSize: 64,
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
      ],
    );
  }

  Widget _buildSectionLabel(String label, bool isDark) {
    return Text(
      label,
      style: GoogleFonts.manrope(
        color: isDark
            ? AppColors.textDarkSecondary
            : AppColors.textLightSecondary,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _buildSourceGrid(bool isDark) {
    return Obx(() {
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: incomeSources.map<Widget>((source) {
          final String name = source['name']!;
          final String icon = source['icon']!;
          final bool isSelected = controller.selectedSource.value == name;

          return GestureDetector(
            onTap: () => controller.setSource(name),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                  Text(icon, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Text(
                    name,
                    style: GoogleFonts.plusJakartaSans(
                      color: isSelected
                          ? AppColors.onPrimary
                          : (isDark
                                ? AppColors.textDarkPrimary
                                : AppColors.textLightPrimary),
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      );
    });
  }

  Widget _buildTransactionTypeGrid(bool isDark) {
    return Obx(() {
      return Row(
        children: transactionTypes.map((type) {
          final bool isSelected =
              controller.selectedTransactionType.value == type['id'];

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: GestureDetector(
                onTap: () => controller.setTransactionType(type['id']),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceContainer
                        : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary.withValues(alpha: 0.3)
                          : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        type['icon'] as IconData,
                        color: isSelected
                            ? AppColors.primary
                            : (isDark
                                  ? AppColors.textDarkSecondary
                                  : AppColors.textLightSecondary),
                        size: 24,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        type['label'].toString().toUpperCase(),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.spaceGrotesk(
                          color: isDark
                              ? AppColors.textDarkSecondary
                              : AppColors.textLightSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      );
    });
  }

  Widget _buildDetailsCard(BuildContext context, bool isDark) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.darkSurfaceContainer
                : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(24),
          ),
          child: TextField(
            controller: controller.notesController,
            maxLines: 3,
            style: GoogleFonts.plusJakartaSans(
              color: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
              fontSize: 14,
            ),
            decoration: InputDecoration(
              hintText: 'Add note or description...',
              hintStyle: GoogleFonts.plusJakartaSans(
                color:
                    (isDark
                            ? AppColors.textDarkSecondary
                            : AppColors.textLightSecondary)
                        .withValues(alpha: 0.4),
                fontSize: 14,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Obx(
          () => _buildPickerTile(
            icon: Icons.calendar_today_outlined,
            label: DateFormat(
              'dd MMMM yyyy',
            ).format(controller.selectedDate.value),
            onTap: () => controller.pickDate(context),
            isDark: isDark,
          ),
        ),
      ],
    );
  }

  Widget _buildPickerTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceContainer
              : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isDark
                  ? AppColors.textDarkSecondary
                  : AppColors.textLightSecondary,
              size: 20,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  color: isDark
                      ? AppColors.textDarkPrimary
                      : AppColors.textLightPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(
              Icons.expand_more_rounded,
              color:
                  (isDark
                          ? AppColors.textDarkSecondary
                          : AppColors.textLightSecondary)
                      .withValues(alpha: 0.5),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSaveButton() {
    return Obx(() {
      final isLoading = controller.walletController.isLoading.value;
      return AppButton(
        label: 'Save Income',
        onPressed: isLoading ? null : controller.save,
        isLoading: isLoading,
      );
    });
  }
}
