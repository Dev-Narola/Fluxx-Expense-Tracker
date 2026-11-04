import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:flux/data/models/transaction.dart';
import 'package:flux/data/models/transaction_type.dart';
import 'package:flux/app/core/services/ads_service.dart';
import 'package:flux/repository/transactions_repository.dart';

enum ExportFormat { pdf, xlsx, csv }

enum ExportDatePreset { thisMonth, lastMonth, last3Months, last6Months, thisYear, custom }

class ExportController extends GetxController {
  ExportController({required this.repository});

  final TransactionsRepository repository;

  final selectedFormat = ExportFormat.pdf.obs;
  final selectedPreset = ExportDatePreset.thisMonth.obs;
  final startDate = DateTime.now().subtract(const Duration(days: 30)).obs;
  final endDate = DateTime.now().obs;
  final isExporting = false.obs;
  final filteredTransactions = <Transaction>[].obs;
  final includeIncome = true.obs;
  final includeExpense = true.obs;

  @override
  void onInit() {
    super.onInit();
    _applyPreset(ExportDatePreset.thisMonth);
    ever(selectedPreset, _applyPreset);
  }

  void _applyPreset(ExportDatePreset preset) {
    final now = DateTime.now();
    switch (preset) {
      case ExportDatePreset.thisMonth:
        startDate.value = DateTime(now.year, now.month, 1);
        endDate.value = now;
      case ExportDatePreset.lastMonth:
        startDate.value = DateTime(now.year, now.month - 1, 1);
        endDate.value = DateTime(now.year, now.month, 0);
      case ExportDatePreset.last3Months:
        startDate.value = DateTime(now.year, now.month - 3, 1);
        endDate.value = now;
      case ExportDatePreset.last6Months:
        startDate.value = DateTime(now.year, now.month - 6, 1);
        endDate.value = now;
      case ExportDatePreset.thisYear:
        startDate.value = DateTime(now.year, 1, 1);
        endDate.value = now;
      case ExportDatePreset.custom:
        break; // keep user-selected dates
    }
    _filterTransactions();
  }

  void setCustomRange(DateTime start, DateTime end) {
    selectedPreset.value = ExportDatePreset.custom;
    startDate.value = start;
    endDate.value = end;
    _filterTransactions();
  }

  void setFormat(ExportFormat format) {
    selectedFormat.value = format;
  }

  void toggleIncome(bool value) {
    includeIncome.value = value;
    _filterTransactions();
  }

  void toggleExpense(bool value) {
    includeExpense.value = value;
    _filterTransactions();
  }

  Future<void> _filterTransactions() async {
    try {
      final data = await repository.getExpensesInRange(
        start: startDate.value,
        end: endDate.value,
      );

      final List<Transaction> mapped = data.map((json) {
        return Transaction(
          id: json['_id'] ?? json['id'] ?? '',
          amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
          type: (json['type'] == 'income') ? TransactionType.income : TransactionType.expense,
          category: json['category']?['name'] ?? 'Other',
          description: json['title'] ?? '',
          date: DateTime.parse(json['date']),
          walletId: json['wallet_id'] ?? '',
        );
      }).toList();

      filteredTransactions.assignAll(mapped.where((tx) {
        if (tx.type == TransactionType.income && !includeIncome.value) return false;
        if (tx.type == TransactionType.expense && !includeExpense.value) return false;
        return true;
      }));
    } catch (e) {
      Get.log('Error filtering transactions for export: $e');
    }
  }

  String get dateRangeLabel {
    final fmt = DateFormat('dd MMM yyyy');
    return '${fmt.format(startDate.value)} — ${fmt.format(endDate.value)}';
  }

  String get presetLabel {
    switch (selectedPreset.value) {
      case ExportDatePreset.thisMonth: return 'This Month';
      case ExportDatePreset.lastMonth: return 'Last Month';
      case ExportDatePreset.last3Months: return 'Last 3 Months';
      case ExportDatePreset.last6Months: return 'Last 6 Months';
      case ExportDatePreset.thisYear: return 'This Year';
      case ExportDatePreset.custom: return 'Custom Range';
    }
  }

  Future<void> export() async {
    // PRD 4.7.2: PDF reports unlock with a rewarded ad.
    if (selectedFormat.value == ExportFormat.pdf && !await Get.find<AdsService>().showRewarded()) {
      Get.snackbar('Export', 'Watch the full ad to unlock the PDF report.');
      return;
    }
    isExporting.value = true;

    try {
      final dio = Get.find<Dio>();
      
      String filter = 'both';
      if (includeIncome.value && !includeExpense.value) filter = 'income';
      if (!includeIncome.value && includeExpense.value) filter = 'expense';
      if (!includeIncome.value && !includeExpense.value) {
        throw Exception("Please select at least one transaction type (Income or Expense).");
      }
      
      String formatStr = selectedFormat.value.name;
      if (formatStr == 'xlsx') formatStr = 'excel';
      
      final response = await dio.post(
        '/v1/export/transactions',
        data: {
          'start_date': DateFormat('yyyy-MM-dd').format(startDate.value),
          'end_date': DateFormat('yyyy-MM-dd').format(endDate.value),
          'format': formatStr,
          'filter': filter,
        },
      );
      
      if (response.statusCode == 202 || response.statusCode == 200) {
        Get.snackbar(
          'Export Scheduled',
          'Your report is being prepared and will be emailed to you shortly.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Export Failed',
        'Could not request export: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isExporting.value = false;
    }
  }
}
