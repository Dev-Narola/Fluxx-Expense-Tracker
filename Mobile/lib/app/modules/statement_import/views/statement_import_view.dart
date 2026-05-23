import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/core/constants/colors.dart';
import 'package:flux/app/data/models/transaction_type.dart';

import '../controllers/statement_import_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';

class StatementImportScreen extends GetView<StatementImportController> {
  const StatementImportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Import Statement'),
      body: Obx(() {
        if (controller.isParsing.value) {
          return _buildParsingState(isDark);
        }
        if (controller.importedTransactions.isEmpty) {
          return _buildEmptyState(isDark);
        }
        return _buildResultsState(isDark);
      }),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const SizedBox(height: 60),
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withOpacity(0.08),
            ),
            child: Icon(
              Icons.upload_file_rounded,
              size: 56,
              color: AppColors.primary.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 32),
          Text(
            'Import Bank Statement',
            style: GoogleFonts.manrope(
              color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Upload your bank statement in CSV or Excel format. We\'ll automatically detect columns and parse transactions.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                fontSize: 14,
                height: 1.6,
              ),
            ),
          ),
          const SizedBox(height: 48),
          _buildFormatCard(
            icon: Icons.table_chart_rounded,
            title: 'CSV / Excel',
            subtitle: '.csv, .xlsx, .xls',
            isDark: isDark,
          ),
          const SizedBox(height: 16),
          Obx(() {
            if (controller.parseError.value != null) {
              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.error.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        controller.parseError.value!,
                        style: GoogleFonts.plusJakartaSans(
                          color: AppColors.error,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }
            return const SizedBox.shrink();
          }),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              label: 'Choose File',
              onPressed: controller.pickFile,
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildParsingState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: CircularProgressIndicator(
              color: AppColors.primary,
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Parsing statement...',
            style: GoogleFonts.manrope(
              color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Obx(() => Text(
            controller.fileName.value,
            style: GoogleFonts.plusJakartaSans(
              color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
              fontSize: 14,
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildResultsState(bool isDark) {
    return Column(
      children: [
        // Header summary
        Container(
          margin: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.description_rounded, color: AppColors.primary, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Obx(() => Text(
                          controller.fileName.value,
                          style: GoogleFonts.plusJakartaSans(
                            color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        )),
                        const SizedBox(height: 4),
                        Obx(() => Text(
                          '${controller.importedTransactions.length} transactions found',
                          style: GoogleFonts.plusJakartaSans(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        )),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: controller.pickFile,
                    child: Text(
                      'Change',
                      style: GoogleFonts.plusJakartaSans(
                        color: AppColors.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Obx(() => GestureDetector(
                    onTap: controller.toggleSelectAll,
                    child: Row(
                      children: [
                        Icon(
                          controller.isAllSelected.value
                              ? Icons.check_box_rounded
                              : Icons.check_box_outline_blank_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Select All',
                          style: GoogleFonts.plusJakartaSans(
                            color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  )),
                  const Spacer(),
                  Obx(() => Text(
                    '${controller.selectedCount} selected',
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                      fontSize: 13,
                    ),
                  )),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        // Transaction list
        Expanded(
          child: Obx(() => ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            itemCount: controller.importedTransactions.length,
            itemBuilder: (context, index) {
              final tx = controller.importedTransactions[index];
              final isSelected = controller.selectedIndices.contains(index);
              return _buildTransactionTile(tx, index, isSelected, isDark);
            },
          )),
        ),

        // Bottom action
        Container(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
            border: Border(
              top: BorderSide(
                color: isDark ? Colors.white10 : Colors.black12,
              ),
            ),
          ),
          child: Obx(() => AppButton(
            label: 'Import ${controller.selectedCount} Transactions',
            onPressed: controller.selectedCount > 0 ? controller.confirmImport : null,
            isLoading: controller.isLoading.value,
          )),
        ),
      ],
    );
  }

  Widget _buildTransactionTile(dynamic tx, int index, bool isSelected, bool isDark) {
    final isExpense = tx.type == TransactionType.expense;

    return GestureDetector(
      onTap: () => controller.toggleSelection(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withOpacity(0.06)
              : (isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppColors.primary.withOpacity(0.3)
                : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: isSelected ? AppColors.primary : (isDark ? Colors.white24 : Colors.black26),
              size: 22,
            ),
            const SizedBox(width: 14),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isExpense
                    ? AppColors.error.withOpacity(0.1)
                    : AppColors.success.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isExpense ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                color: isExpense ? AppColors.error : AppColors.success,
                size: 18,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.description,
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('dd MMM yyyy').format(tx.date),
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '${isExpense ? '-' : '+'}${Get.find<SettingsService>().symbol}${tx.amount.toStringAsFixed(0)}',
              style: GoogleFonts.dmMono(
                color: isExpense ? AppColors.error : AppColors.success,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFormatCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.primary.withOpacity(0.2),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.primary, size: 24),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.manrope(
                  color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: GoogleFonts.plusJakartaSans(
                  color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const Spacer(),
          const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
        ],
      ),
    );
  }
}
