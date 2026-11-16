import 'package:flutter/material.dart';
import 'package:flux/app/core/widgets/icons/category_icon.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/core/constants/colors.dart';

import '../controllers/export_controller.dart';

class ExportScreen extends GetView<ExportController> {
  const ExportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Export Data'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionTitle('DATE RANGE', isDark),
            _buildDatePresetSelector(isDark, context),
            const SizedBox(height: 8),
            Obx(() => _buildDateDisplay(isDark)),
            const SizedBox(height: 28),
            _buildSectionTitle('FORMAT', isDark),
            _buildFormatSelector(isDark),
            const SizedBox(height: 28),
            _buildSectionTitle('FILTERS', isDark),
            _buildFilterToggles(isDark),
            const SizedBox(height: 28),
            _buildSectionTitle('EXPENSE CATEGORIES', isDark),
            _buildCategoryPicker(isDark),
            const SizedBox(height: 28),
            _buildSectionTitle('PREVIEW', isDark),
            _buildPreviewCard(isDark),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              child: Obx(() => AppButton(
                label: controller.isExporting.value ? 'Exporting...' : 'Export & Share',
                onPressed: controller.isExporting.value ? null : controller.export,
                isLoading: controller.isExporting.value,
              )),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14, left: 4),
      child: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  Widget _buildDatePresetSelector(bool isDark, BuildContext context) {
    final presets = [
      (ExportDatePreset.thisMonth, 'This Month'),
      (ExportDatePreset.lastMonth, 'Last Month'),
      (ExportDatePreset.last3Months, '3 Months'),
      (ExportDatePreset.last6Months, '6 Months'),
      (ExportDatePreset.thisYear, 'This Year'),
      (ExportDatePreset.custom, 'Custom'),
    ];

    return Obx(() => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: presets.map((preset) {
        final isActive = controller.selectedPreset.value == preset.$1;
        return GestureDetector(
          onTap: () {
            if (preset.$1 == ExportDatePreset.custom) {
              _showCustomDatePicker(context);
            } else {
              controller.selectedPreset.value = preset.$1;
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isActive
                  ? AppColors.primary.withValues(alpha: 0.15)
                  : (isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isActive ? AppColors.primary.withValues(alpha: 0.5) : Colors.transparent,
              ),
            ),
            child: Text(
              preset.$2,
              style: GoogleFonts.plusJakartaSans(
                color: isActive
                    ? AppColors.primary
                    : (isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary),
                fontSize: 13,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        );
      }).toList(),
    ));
  }

  Widget _buildDateDisplay(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.date_range_rounded, color: AppColors.primary, size: 20),
          const SizedBox(width: 12),
          Text(
            controller.dateRangeLabel,
            style: GoogleFonts.plusJakartaSans(
              color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormatSelector(bool isDark) {
    final formats = [
      (ExportFormat.pdf, Icons.picture_as_pdf_rounded, 'PDF', 'Best for printing'),
      (ExportFormat.xlsx, Icons.table_chart_rounded, 'Excel', 'Best for editing'),
      (ExportFormat.csv, Icons.code_rounded, 'CSV', 'Universal format'),
    ];

    return Obx(() => Row(
      children: formats.map((fmt) {
        final isActive = controller.selectedFormat.value == fmt.$1;
        return Expanded(
          child: GestureDetector(
            onTap: () => controller.setFormat(fmt.$1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: EdgeInsets.only(
                right: fmt.$1 != ExportFormat.csv ? 10 : 0,
              ),
              padding: const EdgeInsets.symmetric(vertical: 18),
              decoration: BoxDecoration(
                color: isActive
                    ? AppColors.primary.withValues(alpha: 0.12)
                    : (isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isActive ? AppColors.primary.withValues(alpha: 0.5) : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    fmt.$2,
                    color: isActive ? AppColors.primary : (isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary),
                    size: 28,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    fmt.$3,
                    style: GoogleFonts.manrope(
                      color: isActive
                          ? AppColors.primary
                          : (isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    fmt.$4,
                    style: GoogleFonts.plusJakartaSans(
                      color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    ));
  }

  Widget _buildFilterToggles(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Obx(() => _buildFilterTile(
            'Include Income',
            Icons.arrow_downward_rounded,
            AppColors.success,
            controller.includeIncome.value,
            controller.toggleIncome,
            isDark,
          )),
          Divider(
            height: 1,
            indent: 56,
            color: isDark ? AppColors.darkSurface : AppColors.lightBackground,
          ),
          Obx(() => _buildFilterTile(
            'Include Expenses',
            Icons.arrow_upward_rounded,
            AppColors.error,
            controller.includeExpense.value,
            controller.toggleExpense,
            isDark,
          )),
        ],
      ),
    );
  }

  // H1: everything ticked means every category, including ones added later.
  Widget _buildCategoryPicker(bool isDark) {
    final muted = isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;
    return Obx(() {
      if (controller.categories.isEmpty) {
        return Text('All categories', style: TextStyle(color: muted));
      }
      final allSelected = controller.selectedCategoryIds.isEmpty;
      return Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          FilterChip(
            label: const Text('All'),
            selected: allSelected,
            onSelected: (_) => controller.selectAllCategories(),
            selectedColor: AppColors.primary.withValues(alpha: 0.25),
            checkmarkColor: AppColors.primary,
          ),
          for (final c in controller.categories)
            FilterChip(
              avatar: CategoryIcon(c['icon']?.toString(), size: 16, color: muted),
              label: Text(c['name']?.toString() ?? ''),
              selected: !allSelected && controller.isCategorySelected((c['_id'] ?? c['id']).toString()),
              onSelected: (_) => controller.toggleCategory((c['_id'] ?? c['id']).toString()),
              selectedColor: AppColors.primary.withValues(alpha: 0.25),
              checkmarkColor: AppColors.primary,
              labelStyle: TextStyle(color: muted),
            ),
        ],
      );
    });
  }

  Widget _buildFilterTile(
    String title,
    IconData icon,
    Color iconColor,
    bool value,
    ValueChanged<bool> onChanged,
    bool isDark,
  ) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: iconColor),
      ),
      title: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: AppColors.darkSurface,
        activeTrackColor: AppColors.primary,
        inactiveThumbColor: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
        inactiveTrackColor: isDark ? AppColors.darkSurface : AppColors.lightBackground,
      ),
    );
  }

  Widget _buildPreviewCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Obx(() {
        final format = controller.selectedFormat.value;
        final ext = format == ExportFormat.pdf ? '.pdf' : (format == ExportFormat.xlsx ? '.xlsx' : '.csv');

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.insert_drive_file_rounded,
                  color: AppColors.primary.withValues(alpha: 0.7),
                  size: 32,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'flux_export$ext',
                        style: GoogleFonts.dmMono(
                          color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        controller.dateRangeLabel,
                        style: GoogleFonts.plusJakartaSans(
                          color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _buildStatChip('Transactions', '${controller.filteredTransactions.length}', isDark),
                const SizedBox(width: 12),
                _buildStatChip(
                  'Types',
                  [
                    if (controller.includeIncome.value) 'Income',
                    if (controller.includeExpense.value) 'Expense',
                  ].join(', '),
                  isDark,
                ),
              ],
            ),
          ],
        );
      }),
    );
  }

  Widget _buildStatChip(String label, String value, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightBackground,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: GoogleFonts.plusJakartaSans(
                color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCustomDatePicker(BuildContext context) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(
        start: controller.startDate.value,
        end: controller.endDate.value,
      ),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: AppColors.primary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      controller.setCustomRange(picked.start, picked.end);
    }
  }
}
