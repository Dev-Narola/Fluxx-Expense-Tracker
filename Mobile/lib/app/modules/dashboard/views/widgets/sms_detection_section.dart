import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flux/app/core/services/sms_service.dart';
import 'package:flux/app/core/constants/colors.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/app/modules/wallets/controllers/wallets_controller.dart';
import 'package:flux/app/routes/app_pages.dart';
import 'package:intl/intl.dart';

class SmsDetectionSection extends StatelessWidget {
  const SmsDetectionSection({super.key});

  @override
  Widget build(BuildContext context) {
    final smsService = Get.find<SmsService>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Obx(() {
      if (smsService.pendingTransactions.isEmpty) {
        return const SizedBox.shrink();
      }

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            Text(
              'Detected from SMS',
              style: GoogleFonts.manrope(
                color: isDark ? AppColors.textDarkPrimary : AppColors.textLightPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: smsService.pendingTransactions.map((tx) {
                  final isExpense = tx['type'] == 'expense';
                  final amount = (tx['amount'] as num?)?.toDouble() ?? 0;
                  final date = DateTime.tryParse(tx['date']?.toString() ?? '')?.toLocal();
                  final externalId = tx['external_id'].toString();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: isExpense
                                ? AppColors.error.withValues(alpha: 0.1)
                                : AppColors.success.withValues(alpha: 0.1),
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
                                tx['title']?.toString() ?? '',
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
                                [
                                  if (date != null) DateFormat('dd MMM yyyy').format(date),
                                  if (tx['possible_duplicate'] == true) 'You may have added this already',
                                ].join(' · '),
                                style: GoogleFonts.plusJakartaSans(
                                  color: tx['possible_duplicate'] == true
                                      ? Colors.orange
                                      : (isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${isExpense ? '-' : '+'}${Get.find<SettingsService>().symbol}${amount.toStringAsFixed(0)}',
                          style: GoogleFonts.dmMono(
                            color: isExpense ? AppColors.error : AppColors.success,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextButton(
                          onPressed: () => _add(smsService, tx),
                          child: const Text('ADD'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          tooltip: 'Dismiss',
                          onPressed: () => smsService.dismissPending(externalId),
                          color: isDark ? AppColors.textDarkSecondary : AppColors.textLightSecondary,
                          iconSize: 20,
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      );
    });
  }

  Future<void> _add(SmsService smsService, Map<String, dynamic> tx) async {
    if (tx['type'] == 'expense') {
      Get.toNamed(Routes.ADD_TRANSACTION, arguments: smsService.expensePrefill(tx));
      return;
    }
    final symbol = Get.find<SettingsService>().symbol;
    final ok = await Get.dialog<bool>(AlertDialog(
      title: const Text('Add this income?'),
      content: Text('${tx['title']}: $symbol${tx['amount']}'),
      actions: [
        TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Get.back(result: true), child: const Text('Add')),
      ],
    ));
    if (ok != true) return;
    try {
      await smsService.commitIncome(tx);
      if (Get.isRegistered<WalletsController>()) {
        await Get.find<WalletsController>().fetchWallets();
      }
      Get.snackbar('Added', 'Income added to your wallet.');
    } catch (e) {
      Get.snackbar('Error', apiErrorMessage(e, fallback: 'Could not add this income.'));
    }
  }
}
