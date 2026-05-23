import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../../data/providers/transactions_provider.dart';
import '../../../data/repositories/transactions_repository.dart';
import '../../../core/services/sync_service.dart';
import '../../../routes/app_pages.dart';
import '../../wallets/controllers/wallets_controller.dart';

class TransactionsController extends GetxController {
  TransactionsController({required this.repository, this.walletsController});

  final TransactionsRepository repository;
  final WalletsController? walletsController;
  final syncService = Get.find<SyncService>();

  final expenses = <dynamic>[].obs;
  final filteredExpenses = <dynamic>[].obs;
  final searchQuery = ''.obs;
  final selectedExpense = Rxn<Map<String, dynamic>>();
  final isLoading = false.obs;
  final isUploadingBill = false.obs;
  final suggestedAmount = 0.0.obs;
  final suggestedMerchant = ''.obs;
  final showOcrSuggestion = false.obs;

  final int _limit = 20;

  bool isSyncing(String? id) => id != null && syncService.syncingIds.contains(id);
  bool isPending(dynamic exp) => exp['synced'] == false;

  TransactionsProvider get apiService => repository.provider;

  @override
  void onInit() {
    debugPrint('⚡ TransactionsController: onInit');
    super.onInit();
  }

  @override
  void onReady() {
    debugPrint('✨ TransactionsController: onReady');
    super.onReady();
    debounce(searchQuery, (_) => _filterExpenses(), time: const Duration(milliseconds: 500));
    fetchExpenses();
  }

  void _filterExpenses() {
    final query = searchQuery.value.toLowerCase().trim();
    if (query.isEmpty) {
      filteredExpenses.assignAll(expenses);
    } else {
      filteredExpenses.assignAll(expenses.where((exp) {
        final title = (exp['title'] ?? '').toString().toLowerCase();
        final note = (exp['note'] ?? '').toString().toLowerCase();
        return title.contains(query) || note.contains(query);
      }));
    }
  }

  Future<void> fetchExpenses({bool reset = true}) async {
    if (reset) {
      isLoading.value = true;
      expenses.clear();
      filteredExpenses.clear();
    }

    try {
      final data = await repository.getExpenses(
        skip: expenses.length,
        limit: _limit,
      );
      expenses.addAll(data);
      _filterExpenses();
    } catch (_) {
      Get.snackbar('Error', 'Failed to load expenses');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchExpenseDetail(String id) async {
    isLoading.value = true;
    try {
      final data = await repository.getExpense(id);
      selectedExpense.value = data;
      final index = expenses.indexWhere(
        (item) => (item['_id'] ?? item['id']) == id,
      );
      if (index != -1) {
        expenses[index] = data;
        expenses.refresh();
        _filterExpenses();
      }
    } catch (_) {
      Get.snackbar('Error', 'Failed to load expense details');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> updateExpense(
    String id,
    Map<String, dynamic> data, {
    String? localImagePath,
    bool removeExistingBill = false,
  }) async {
    isLoading.value = true;
    try {
      await repository.updateExpense(id, data);

      if (removeExistingBill && localImagePath == null) {
        await repository.removeBill(id);
      }

      if (localImagePath != null) {
        await _uploadBillForExpense(id, localImagePath);
      }

      debugPrint('✅ TransactionsController: Update success. Navigating home...');
      
      // Navigate back to the existing dashboard instead of destroying the route stack
      Get.back();
      Get.snackbar('Success', 'Expense updated successfully!');

      // Run refreshes in background without awaiting
      try {
        fetchExpenses(reset: true);
        walletsController?.fetchWallets();
      } catch (e) {
        debugPrint('⚠️ Background refresh error: $e');
      }
    } catch (_) {
      Get.snackbar('Error', 'Failed to update expense');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> addExpense(
    Map<String, dynamic> data, {
    String? localImagePath,
  }) async {
    isLoading.value = true;
    try {
      final newExpense = await repository.createExpense(data);

      if (localImagePath != null) {
        await _uploadBillForExpense(newExpense['_id'], localImagePath);
      }

      debugPrint('✅ TransactionsController: Add success. Navigating home...');

      // Navigate back to the existing dashboard instead of destroying the route stack
      Get.back();
      Get.snackbar('Success', 'Expense logged successfully!');

      // Run refreshes in background
      try {
        fetchExpenses(reset: true);
        walletsController?.fetchWallets();
      } catch (e) {
        debugPrint('⚠️ Background refresh error: $e');
      }
    } catch (_) {
      Get.snackbar('Error', 'Failed to save expense');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _uploadBillForExpense(String expenseId, String filePath) async {
    isUploadingBill.value = true;
    try {
      final result = await repository.uploadBill(expenseId, filePath);
      if (result['ocr_suggestions'] != null) {
        final suggestion = result['ocr_suggestions'];
        suggestedAmount.value = suggestion['amount']?.toDouble() ?? 0.0;
        suggestedMerchant.value = suggestion['merchant'] ?? '';

        if (suggestedAmount.value > 0 || suggestedMerchant.value.isNotEmpty) {
          showOcrSuggestion.value = true;
          _showOcrToast();
        }
      }
    } catch (_) {
      Get.snackbar('Warning', 'Bill saved, but upload failed to process.');
    } finally {
      isUploadingBill.value = false;
    }
  }

  void _showOcrToast() {
    Get.snackbar(
      'OCR Result Detected',
      'Extracted: Rs ${suggestedAmount.value} from ${suggestedMerchant.value}',
      snackPosition: SnackPosition.TOP,
      duration: const Duration(seconds: 5),
      mainButton: TextButton(
        onPressed: () {
          Get.back();
          Get.snackbar(
            'Applied',
            'Details auto-filled.',
            backgroundColor: Colors.green,
            colorText: Colors.white,
          );
        },
        child: const Text(
          'Apply',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      backgroundColor: Colors.blueAccent,
      colorText: Colors.white,
    );
  }

  Future<void> deleteExpense(String id) async {
    try {
      await repository.deleteExpense(id);
      expenses.removeWhere((item) => item['_id'] == id);
      Get.snackbar(
        'Success',
        'Expense soft-deleted and wallet debits reversed.',
      );
    } catch (_) {
      Get.snackbar('Error', 'Could not delete expense');
    }
  }

  Future<String?> pickImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 50,
    );
    return image?.path;
  }

  Future<void> submitExpenseForm({
    required String amountText,
    required String title,
    required String? categoryId,
    required DateTime selectedDate,
    required String selectedPaymentMethod,
    required String notes,
    required bool isRecurring,
    required bool isEditMode,
    String? editingExpenseId,
    String? localImagePath,
    bool removeExistingBill = false,
  }) async {
    if (isLoading.value) {
      debugPrint('🚫 TransactionsController: Submission already in progress, ignoring...');
      return;
    }

    if (amountText.isEmpty || title.isEmpty || categoryId == null) {
      Get.snackbar(
        'Missing Fields',
        'Please fill amount, title, and select a category.',
        colorText: Colors.white,
        backgroundColor: Colors.red,
      );
      return;
    }

    final expenseData = {
      'title': title,
      'amount': double.parse(amountText),
      'category_id': categoryId,
      'date': selectedDate.toIso8601String(),
      'payment_method': selectedPaymentMethod,
      'note': notes,
      'is_recurring': isRecurring,
    };

    if (isEditMode && editingExpenseId != null) {
      await updateExpense(
        editingExpenseId,
        expenseData,
        localImagePath: localImagePath,
        removeExistingBill: removeExistingBill,
      );
      return;
    }

    await addExpense(expenseData, localImagePath: localImagePath);
  }

  void confirmDeleteExpense(String id) {
    Get.defaultDialog(
      backgroundColor: const Color(0xFF131313),
      title: 'Delete Transaction',
      titleStyle: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w800,
      ),
      middleText:
          'This action cannot be undone. Are you sure you want to remove this record?',
      middleTextStyle: const TextStyle(color: Color(0xFF8E937B)),
      textCancel: 'Keep It',
      cancelTextColor: Colors.white,
      textConfirm: 'Delete',
      confirmTextColor: Colors.black,
      buttonColor: Colors.red,
      onConfirm: () async {
        Get.back();
        await deleteExpense(id);
        Get.back();
      },
    );
  }

  @override
  void onClose() {
    expenses.clear();
    selectedExpense.value = null;
    super.onClose();
  }
}

typedef ExpenseController = TransactionsController;
