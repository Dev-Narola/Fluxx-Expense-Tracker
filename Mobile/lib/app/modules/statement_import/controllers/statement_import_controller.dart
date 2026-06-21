import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';
import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:string_similarity/string_similarity.dart';
import 'package:uuid/uuid.dart';

import '../../../core/values/app_colors.dart';
import 'package:flux/data/models/transaction.dart';
import 'package:flux/data/models/transaction_type.dart';
import 'package:flux/repository/transactions_repository.dart';
import 'package:flux/app/core/services/settings_service.dart';

class StatementImportController extends GetxController {
  StatementImportController({required this.repository});

  final TransactionsRepository repository;

  final importedTransactions = <Transaction>[].obs;
  final selectedIndices = <int>{}.obs;
  final isLoading = false.obs;
  final isParsing = false.obs;
  final fileName = ''.obs;
  final parseError = RxnString();
  final isAllSelected = true.obs;

  static const _knownDateHeaders = [
    'date',
    'txn date',
    'transaction date',
    'value date',
    'posting date',
    'trans date',
    'book date',
  ];

  static const _knownAmountHeaders = [
    'amount',
    'debit',
    'credit',
    'withdrawal',
    'deposit',
    'debit amount',
    'credit amount',
    'transaction amount',
  ];

  static const _knownDescHeaders = [
    'description',
    'narration',
    'particulars',
    'details',
    'transaction details',
    'remarks',
    'reference',
  ];

  Future<void> pickFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'xlsx', 'xls'],
    );

    if (result == null || result.files.isEmpty) return;

    final file = result.files.single;
    fileName.value = file.name;
    parseError.value = null;

    if (file.path == null) return;

    isParsing.value = true;

    try {
      final extension = file.extension?.toLowerCase() ?? '';
      if (extension == 'csv') {
        await _parseCsv(File(file.path!));
      } else if (extension == 'xlsx' || extension == 'xls') {
        await _parseExcel(File(file.path!));
      }
      _selectAll();
    } catch (e) {
      parseError.value = 'Failed to parse file: $e';
      importedTransactions.clear();
    } finally {
      isParsing.value = false;
    }
  }

  Future<void> _parseCsv(File file) async {
    final content = await file.readAsString();
    final rows = const CsvToListConverter(eol: '\n').convert(content);

    if (rows.length < 2) {
      parseError.value = 'File has no data rows.';
      return;
    }

    final headers = rows.first
        .map((e) => e.toString().toLowerCase().trim())
        .toList();
    final mapping = _mapColumns(headers);

    if (mapping.dateIndex == -1) {
      parseError.value = 'Could not find a date column.';
      return;
    }
    if (mapping.amountIndex == -1 && mapping.debitIndex == -1) {
      parseError.value = 'Could not find an amount column.';
      return;
    }

    final transactions = <Transaction>[];
    for (int i = 1; i < rows.length; i++) {
      final tx = _rowToTransaction(rows[i], mapping);
      if (tx != null) transactions.add(tx);
    }

    importedTransactions.assignAll(transactions);
  }

  Future<void> _parseExcel(File file) async {
    final bytes = await file.readAsBytes();
    final excel = Excel.decodeBytes(bytes);
    final sheet = excel.tables[excel.tables.keys.first];

    if (sheet == null || sheet.maxRows < 2) {
      parseError.value = 'Spreadsheet has no data rows.';
      return;
    }

    final headerRow = sheet.row(0);
    final headers = headerRow
        .map((c) => (c?.value?.toString() ?? '').toLowerCase().trim())
        .toList();
    final mapping = _mapColumns(headers);

    if (mapping.dateIndex == -1) {
      parseError.value = 'Could not find a date column.';
      return;
    }
    if (mapping.amountIndex == -1 && mapping.debitIndex == -1) {
      parseError.value = 'Could not find an amount column.';
      return;
    }

    final transactions = <Transaction>[];
    for (int i = 1; i < sheet.maxRows; i++) {
      final row = sheet.row(i).map((c) => c?.value?.toString() ?? '').toList();
      final tx = _rowToTransaction(row, mapping);
      if (tx != null) transactions.add(tx);
    }

    importedTransactions.assignAll(transactions);
  }

  _ColumnMapping _mapColumns(List<String> headers) {
    return _ColumnMapping(
      dateIndex: _findBestMatch(headers, _knownDateHeaders),
      amountIndex: _findBestMatch(headers, _knownAmountHeaders),
      debitIndex: _findBestMatch(headers, [
        'debit',
        'withdrawal',
        'debit amount',
      ]),
      creditIndex: _findBestMatch(headers, [
        'credit',
        'deposit',
        'credit amount',
      ]),
      descIndex: _findBestMatch(headers, _knownDescHeaders),
    );
  }

  int _findBestMatch(List<String> headers, List<String> candidates) {
    int bestIndex = -1;
    double bestScore = 0.4; // minimum threshold

    for (int i = 0; i < headers.length; i++) {
      for (final candidate in candidates) {
        final score = headers[i].similarityTo(candidate);
        if (score > bestScore) {
          bestScore = score;
          bestIndex = i;
        }
      }
    }

    return bestIndex;
  }

  Transaction? _rowToTransaction(List<dynamic> row, _ColumnMapping mapping) {
    try {
      final dateStr = _cellValue(row, mapping.dateIndex);
      if (dateStr.isEmpty) return null;

      final date = _parseDate(dateStr);
      if (date == null) return null;

      double amount = 0;
      TransactionType type = TransactionType.expense;

      if (mapping.debitIndex != -1 && mapping.creditIndex != -1) {
        final debit = _parseAmount(_cellValue(row, mapping.debitIndex));
        final credit = _parseAmount(_cellValue(row, mapping.creditIndex));
        if (debit > 0) {
          amount = debit;
          type = TransactionType.expense;
        } else if (credit > 0) {
          amount = credit;
          type = TransactionType.income;
        } else {
          return null;
        }
      } else if (mapping.amountIndex != -1) {
        final raw = _parseAmount(_cellValue(row, mapping.amountIndex));
        if (raw == 0) return null;
        amount = raw.abs();
        type = raw < 0 ? TransactionType.expense : TransactionType.income;
      }

      final description = mapping.descIndex != -1
          ? _cellValue(row, mapping.descIndex)
          : 'Imported transaction';

      return Transaction(
        id: const Uuid().v4(),
        amount: amount,
        type: type,
        category: 'Other',
        description: description.length > 80
            ? '${description.substring(0, 77)}...'
            : description,
        date: date,
        isAutoRecorded: true,
        walletId: '',
        source: TransactionSource.bank,
      );
    } catch (_) {
      return null;
    }
  }

  String _cellValue(List<dynamic> row, int index) {
    if (index < 0 || index >= row.length) return '';
    return row[index]?.toString().trim() ?? '';
  }

  double _parseAmount(String raw) {
    if (raw.isEmpty) return 0;
    final cleaned = raw.replaceAll(RegExp('[${Get.find<SettingsService>().symbol},\\s]'), '');
    return double.tryParse(cleaned) ?? 0;
  }

  DateTime? _parseDate(String raw) {
    final formats = [
      RegExp(r'^(\d{2})/(\d{2})/(\d{4})$'), // dd/MM/yyyy
      RegExp(r'^(\d{2})-(\d{2})-(\d{4})$'), // dd-MM-yyyy
      RegExp(r'^(\d{4})-(\d{2})-(\d{2})$'), // yyyy-MM-dd
      RegExp(r'^(\d{2})/(\d{2})/(\d{2})$'), // dd/MM/yy
    ];

    for (final fmt in formats) {
      final match = fmt.firstMatch(raw.trim());
      if (match == null) continue;

      try {
        if (match.groupCount == 3) {
          final g1 = int.parse(match.group(1)!);
          final g2 = int.parse(match.group(2)!);
          final g3 = int.parse(match.group(3)!);

          if (g1 > 31) return DateTime(g1, g2, g3); // yyyy-MM-dd
          if (g3 < 100) return DateTime(2000 + g3, g2, g1); // dd/MM/yy
          return DateTime(g3, g2, g1); // dd/MM/yyyy or dd-MM-yyyy
        }
      } catch (_) {
        continue;
      }
    }

    return DateTime.tryParse(raw);
  }

  void toggleSelection(int index) {
    if (selectedIndices.contains(index)) {
      selectedIndices.remove(index);
    } else {
      selectedIndices.add(index);
    }
    isAllSelected.value = selectedIndices.length == importedTransactions.length;
  }

  void toggleSelectAll() {
    if (isAllSelected.value) {
      selectedIndices.clear();
      isAllSelected.value = false;
    } else {
      _selectAll();
    }
  }

  void _selectAll() {
    selectedIndices.assignAll(
      List.generate(importedTransactions.length, (i) => i),
    );
    isAllSelected.value = true;
  }

  int get selectedCount => selectedIndices.length;

  Future<void> confirmImport() async {
    if (selectedIndices.isEmpty) return;

    isLoading.value = true;

    try {
      final selectedTxs = selectedIndices
          .map((i) => importedTransactions[i])
          .toList();

      final dataList = selectedTxs
          .map(
            (tx) => {
              'title': tx.description,
              'amount': tx.amount,
              'category_id':
                  '65e3b1234567890123456789', // Default 'Other' ID or similar
              'date': tx.date.toIso8601String(),
              'payment_method': 'Imported',
              'note': 'Imported from ${fileName.value}',
              'source': 'statement',
            },
          )
          .toList();

      await repository.createExpenses(dataList);

      final count = selectedIndices.length;
      importedTransactions.clear();
      selectedIndices.clear();
      fileName.value = '';

      Get.back();
      Get.snackbar(
        'Import Complete',
        '$count transactions imported successfully.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.success.withValues(alpha: 0.9),
        colorText: AppColors.onPrimary,
      );
    } catch (e) {
      Get.snackbar(
        'Import Failed',
        'Failed to save transactions: $e',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.error.withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }
}

class _ColumnMapping {
  final int dateIndex;
  final int amountIndex;
  final int debitIndex;
  final int creditIndex;
  final int descIndex;

  const _ColumnMapping({
    required this.dateIndex,
    required this.amountIndex,
    required this.debitIndex,
    required this.creditIndex,
    required this.descIndex,
  });
}
