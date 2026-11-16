import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:flux/data/models/transaction.dart';
import 'package:flux/data/models/transaction_type.dart';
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
  /// Empty means every category (H1).
  final selectedCategoryIds = <String>[].obs;
  final categories = <Map<String, dynamic>>[].obs;

  @override
  void onInit() {
    super.onInit();
    _applyPreset(ExportDatePreset.thisMonth);
    ever(selectedPreset, _applyPreset);
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final data = await repository.getCategories();
      categories.assignAll(data.map((c) => Map<String, dynamic>.from(c as Map)));
    } catch (_) {}
  }

  bool isCategorySelected(String id) => selectedCategoryIds.isEmpty || selectedCategoryIds.contains(id);

  /// Empty means all. From "All", tapping a category exports only that one; later taps
  /// add or remove. Ticking every one, or unticking the last, goes back to "All".
  void toggleCategory(String id) {
    final total = categories.length;
    if (selectedCategoryIds.isEmpty) {
      selectedCategoryIds.assignAll([id]);
    } else if (selectedCategoryIds.contains(id)) {
      selectedCategoryIds.remove(id);
    } else {
      selectedCategoryIds.add(id);
      if (selectedCategoryIds.length == total) selectedCategoryIds.clear();
    }
    _filterTransactions();
  }

  void selectAllCategories() {
    selectedCategoryIds.clear();
    _filterTransactions();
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

      final categoryOf = {
        for (final json in data) (json['_id'] ?? json['id'] ?? '').toString(): _categoryId(json),
      };
      filteredTransactions.assignAll(mapped.where((tx) {
        if (tx.type == TransactionType.income && !includeIncome.value) return false;
        if (tx.type == TransactionType.expense && !includeExpense.value) return false;
        if (tx.type == TransactionType.expense &&
            selectedCategoryIds.isNotEmpty &&
            !selectedCategoryIds.contains(categoryOf[tx.id])) {
          return false;
        }
        return true;
      }));
    } catch (e) {
      Get.log('Error filtering transactions for export: $e');
    }
  }

  static String _categoryId(dynamic json) {
    final raw = json['category_id'] ?? json['category'];
    if (raw is Map) return (raw['_id'] ?? raw['id'] ?? '').toString();
    return raw?.toString() ?? '';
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
    if (!includeIncome.value && !includeExpense.value) {
      Get.snackbar('Export', 'Select income, expenses or both.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    isExporting.value = true;
    try {
      final filter = includeIncome.value && includeExpense.value
          ? 'both'
          : (includeIncome.value ? 'income' : 'expense');
      final formatStr =
          selectedFormat.value == ExportFormat.xlsx ? 'excel' : selectedFormat.value.name;

      final response = await Get.find<Dio>().post<List<int>>(
        '/v1/export/transactions',
        data: {
          'start_date': DateFormat('yyyy-MM-dd').format(startDate.value),
          'end_date': DateFormat('yyyy-MM-dd').format(endDate.value),
          'format': formatStr,
          'filter': filter,
          if (selectedCategoryIds.isNotEmpty) 'category_ids': selectedCategoryIds.toList(),
        },
        options: Options(responseType: ResponseType.bytes),
      );

      final ext = formatStr == 'excel' ? 'xlsx' : formatStr;
      final name = RegExp(r'filename="(.+)"')
              .firstMatch(response.headers.value('content-disposition') ?? '')
              ?.group(1) ??
          'flux_export.$ext';
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$name');
      await file.writeAsBytes(response.data!);
      await Share.shareXFiles([XFile(file.path)]);
    } on DioException catch (e) {
      Get.snackbar('Export failed', _errorDetail(e), snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      Get.snackbar('Export failed', 'Could not save the file: $e',
          snackPosition: SnackPosition.BOTTOM);
    } finally {
      isExporting.value = false;
    }
  }

  /// The server's `detail`, which arrives as bytes because of [ResponseType.bytes].
  String _errorDetail(DioException e) {
    final data = e.response?.data;
    if (data is List<int>) {
      final text = utf8.decode(data, allowMalformed: true);
      final match = RegExp(r'"detail"\s*:\s*"([^"]+)"').firstMatch(text);
      if (match != null) return match.group(1)!;
    }
    return 'Could not export. Check your connection and try again.';
  }
}
