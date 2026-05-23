import 'dart:io';

import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../data/models/transaction.dart';
import '../../../data/models/transaction_type.dart';
import '../../transactions/controllers/transactions_controller.dart';
import '../../../data/repositories/transactions_repository.dart';
import 'package:flux/app/core/services/settings_service.dart';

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
  final exportedFile = Rxn<File>();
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
      print('Error filtering transactions for export: $e');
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
    isExporting.value = true;

    try {
      final dir = await getApplicationDocumentsDirectory();
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      File file;

      switch (selectedFormat.value) {
        case ExportFormat.pdf:
          file = await _exportPdf(dir, timestamp);
        case ExportFormat.xlsx:
          file = await _exportXlsx(dir, timestamp);
        case ExportFormat.csv:
          file = await _exportCsv(dir, timestamp);
      }

      exportedFile.value = file;
      await Share.shareXFiles([XFile(file.path)]);
    } catch (e) {
      Get.snackbar(
        'Export Failed',
        'Could not export: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isExporting.value = false;
    }
  }

  Future<File> _exportPdf(Directory dir, String timestamp) async {
    final pdf = pw.Document();
    final fmt = DateFormat('dd MMM yyyy');

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text('Flux — Transaction Report',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
          ),
          pw.Text('Period: ${fmt.format(startDate.value)} — ${fmt.format(endDate.value)}'),
          pw.SizedBox(height: 16),
          pw.Text('Total Transactions: ${filteredTransactions.length}'),
          pw.SizedBox(height: 16),
          if (filteredTransactions.isNotEmpty)
            pw.TableHelper.fromTextArray(
              headers: ['Date', 'Description', 'Category', 'Type', 'Amount'],
              data: filteredTransactions.map((tx) => [
                DateFormat('dd/MM/yyyy').format(tx.date),
                tx.description,
                tx.category,
                tx.type.name,
                '${Get.find<SettingsService>().symbol}${tx.amount.toStringAsFixed(2)}',
              ]).toList(),
            ),
        ],
      ),
    );

    final file = File('${dir.path}/flux_export_$timestamp.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  Future<File> _exportXlsx(Directory dir, String timestamp) async {
    final excel = Excel.createExcel();
    final sheet = excel['Transactions'];

    sheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Description'),
      TextCellValue('Category'),
      TextCellValue('Type'),
      TextCellValue('Amount'),
    ]);

    for (final tx in filteredTransactions) {
      sheet.appendRow([
        TextCellValue(DateFormat('dd/MM/yyyy').format(tx.date)),
        TextCellValue(tx.description),
        TextCellValue(tx.category),
        TextCellValue(tx.type.name),
        TextCellValue(tx.amount.toStringAsFixed(2)),
      ]);
    }

    final file = File('${dir.path}/flux_export_$timestamp.xlsx');
    await file.writeAsBytes(excel.encode()!);
    return file;
  }

  Future<File> _exportCsv(Directory dir, String timestamp) async {
    final buffer = StringBuffer();
    buffer.writeln('Date,Description,Category,Type,Amount');

    for (final tx in filteredTransactions) {
      final desc = tx.description.replaceAll(',', ';');
      buffer.writeln(
        '${DateFormat('dd/MM/yyyy').format(tx.date)},$desc,${tx.category},${tx.type.name},${tx.amount.toStringAsFixed(2)}',
      );
    }

    final file = File('${dir.path}/flux_export_$timestamp.csv');
    await file.writeAsString(buffer.toString());
    return file;
  }
}
