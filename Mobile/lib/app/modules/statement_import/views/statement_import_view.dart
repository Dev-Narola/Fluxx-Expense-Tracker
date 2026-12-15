import 'package:flutter/material.dart';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:flux/app/core/widgets/icons/category_icon.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flux/app/core/widgets/app_bars/full_screen_app_bar.dart';
import 'package:flux/app/core/widgets/buttons/app_button.dart';
import 'package:flux/app/core/constants/colors.dart';

import '../controllers/statement_import_controller.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/core/utils/money_format.dart';

class StatementImportScreen extends GetView<StatementImportController> {
  const StatementImportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: const FullScreenAppBar(title: 'Import Statement'),
      body: Obx(() {
        if (controller.isParsing.value) return _buildParsingState(isDark);
        if (controller.items.isEmpty) return _buildEmptyState(isDark);
        return _buildResultsState(context, isDark);
      }),
    );
  }

  Color _text(bool isDark) => isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary;
  Color _muted(bool isDark) => isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary;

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
              color: AppColors.primary.withValues(alpha: 0.08),
            ),
            child: Icon(Icons.upload_file_rounded, size: 56, color: AppColors.primary.withValues(alpha: 0.7)),
          ),
          const SizedBox(height: 32),
          Text(
            'Import a bank statement',
            style: GoogleFonts.manrope(color: _text(isDark), fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Text(
            'Download your statement from net banking as a PDF, Excel (.xlsx or .xls) or CSV file, '
            'then pick it here. Locked PDFs work too: you\'ll be asked for the password. '
            'You review every line before anything is added. Up to 5 MB and 5,000 lines.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(color: _muted(isDark), fontSize: 14, height: 1.6),
          ),
          Obx(() {
            final error = controller.parseError.value;
            if (error == null) return const SizedBox(height: 0);
            return Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Text(
                error,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  color: isDark ? AppColors.error : AppColors.errorLight,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          }),
          const SizedBox(height: 40),
          SizedBox(
            width: double.infinity,
            child: AppButton(label: 'Choose a file', onPressed: controller.pickFile),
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
          const SizedBox(
            width: 64,
            height: 64,
            child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 3),
          ),
          const SizedBox(height: 24),
          Text(
            'Reading statement...',
            style: GoogleFonts.manrope(color: _text(isDark), fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Obx(() => Text(
                controller.fileName.value,
                style: GoogleFonts.plusJakartaSans(color: _muted(isDark), fontSize: 14),
              )),
        ],
      ),
    );
  }

  Widget _buildResultsState(BuildContext context, bool isDark) {
    final summary = controller.summary;
    final already = (summary['already_imported'] as num?) ?? 0;
    final dupes = (summary['possible_duplicates'] as num?) ?? 0;
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.description_rounded, color: AppColors.primary, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          controller.fileName.value,
                          style: GoogleFonts.plusJakartaSans(
                            color: _text(isDark),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${summary['expenses'] ?? 0} expenses · ${summary['income'] ?? 0} income',
                          style: GoogleFonts.plusJakartaSans(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(onPressed: controller.pickFile, child: const Text('Change')),
                ],
              ),
              if (already > 0 || dupes > 0) ...[
                const SizedBox(height: 10),
                Text(
                  [
                    if (already > 0) '$already already imported (unticked)',
                    if (dupes > 0) '$dupes may already be in Flux',
                  ].join(' · '),
                  style: GoogleFonts.plusJakartaSans(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: 6),
              Text(
                'Lines older than your opening balance are saved for history but don\'t change '
                'your balance, because that balance already includes them.',
                style: GoogleFonts.plusJakartaSans(color: _muted(isDark), fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 12),
              WalletPicker(selected: controller.walletId, label: 'Import into'),
              const SizedBox(height: 12),
              Row(
                children: [
                  GestureDetector(
                    onTap: controller.toggleSelectAll,
                    child: Row(
                      children: [
                        Icon(
                          controller.isAllSelected
                              ? Icons.check_box_rounded
                              : Icons.check_box_outline_blank_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Select all',
                          style: GoogleFonts.plusJakartaSans(
                            color: _muted(isDark),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${controller.selectedCount} selected',
                    style: GoogleFonts.plusJakartaSans(color: _muted(isDark), fontSize: 13),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            itemCount: controller.items.length,
            // Own Obx: list items build lazily, outside the screen's Obx.
            itemBuilder: (context, index) => Obx(() => _buildLine(context, index, isDark)),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
            border: Border(top: BorderSide(color: isDark ? Colors.white10 : Colors.black12)),
          ),
          child: AppButton(
            label: 'Import ${controller.selectedCount} lines',
            onPressed: controller.selectedCount > 0 ? controller.confirmImport : null,
            isLoading: controller.isLoading.value,
          ),
        ),
      ],
    );
  }

  Widget _buildLine(BuildContext context, int index, bool isDark) {
    final item = controller.items[index];
    final isExpense = item['type'] == 'expense';
    final already = item['already_imported'] == true;
    final isSelected = controller.selectedIndices.contains(index);
    final date = DateTime.tryParse(item['date']?.toString() ?? '')?.toLocal();
    final amount = ((item['amount'] as num?) ?? 0).toDouble();
    final symbol = Get.find<SettingsService>().symbol;

    return Opacity(
      opacity: already ? 0.5 : 1,
      child: GestureDetector(
        onTap: () => controller.toggleSelection(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.06)
                : (isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? AppColors.primary.withValues(alpha: 0.3) : Colors.transparent,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: isSelected ? AppColors.primary : (isDark ? Colors.white24 : Colors.black26),
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['title']?.toString() ?? '',
                      style: GoogleFonts.plusJakartaSans(color: _text(isDark), fontSize: 13, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      date == null ? '' : DateFormat('dd MMM yyyy').format(date),
                      style: GoogleFonts.plusJakartaSans(color: _muted(isDark), fontSize: 11),
                    ),
                    if (already)
                      _tag('Already imported', _muted(isDark))
                    else if (item['possible_duplicate'] == true)
                      _tag('You may have added this already', Colors.orange),
                    if (isExpense && !already)
                      GestureDetector(
                        onTap: () => _pickCategory(context, index, isDark),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                controller.categoryNameFor(index),
                                style: GoogleFonts.plusJakartaSans(
                                  color: AppColors.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Icon(Icons.arrow_drop_down_rounded, color: AppColors.primary, size: 18),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                '${isExpense ? '-' : '+'}$symbol${moneyFormat('#,##,##0.##').format(amount)}',
                style: GoogleFonts.dmMono(
                  color: isExpense ? AppColors.error : AppColors.success,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tag(String text, Color color) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(text, style: GoogleFonts.plusJakartaSans(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
      );

  Future<void> _pickCategory(BuildContext context, int index, bool isDark) async {
    final chosen = await Get.bottomSheet<String>(
      SafeArea(
        child: Material(
          color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final c in controller.categories)
                  ListTile(
                    leading: CategoryIcon(c['icon']?.toString(), size: 22),
                    title: Text(c['name']?.toString() ?? ''),
                    selected: (c['_id'] ?? c['id']).toString() == controller.categoryIdFor(index),
                    onTap: () => Get.back(result: (c['_id'] ?? c['id']).toString()),
                  ),
              ],
            ),
          ),
        ),
      ),
      isScrollControlled: true,
    );
    if (chosen != null) controller.setCategory(index, chosen);
  }
}
