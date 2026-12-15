import 'package:dio/dio.dart';
import 'package:flux/app/core/services/settings_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import 'package:flux/app/core/services/sms_service.dart';
import 'package:flux/app/core/utils/api_error.dart';

import 'package:flux/repository/transactions_repository.dart';
import 'package:flux/repository/wallets_repository.dart';
import '../../../core/services/sync_service.dart';
import '../../../routes/app_pages.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../wallets/controllers/wallets_controller.dart';

class TransactionsController extends GetxController {
  TransactionsController({
    required this.repository,
    required this.walletsRepository,
    this.walletsController,
  });

  final TransactionsRepository repository;
  final WalletsRepository walletsRepository;
  final WalletsController? walletsController;
  final syncService = Get.find<SyncService>();

  final expenses = <dynamic>[].obs;
  /// What the list shows. The server does the filtering (D2), so it's [expenses].
  final filteredExpenses = <dynamic>[].obs;
  final searchQuery = ''.obs;
  final transactionFilter = 'All'.obs;

  // Filter sheet (D2). Category and payment method only match expenses.
  final sort = '-date'.obs;
  final filterStart = Rxn<DateTime>();
  final filterEnd = Rxn<DateTime>();
  final filterCategoryId = RxnString();
  final filterPaymentMethod = RxnString();
  final filterMinAmount = RxnDouble();
  final filterMaxAmount = RxnDouble();
  final categories = <Map<String, dynamic>>[].obs;
  final hasMore = true.obs;
  int _generation = 0;
  final selectedExpense = Rxn<Map<String, dynamic>>();
  final isLoading = false.obs;
  final isUploadingBill = false.obs;

  final int _limit = 20;
  bool _isFetching = false;

  bool isSyncing(String? id) => id != null && syncService.syncingIds.contains(id);
  bool isPending(dynamic exp) => exp['synced'] == false;

  @override
  void onInit() {
    debugPrint('⚡ TransactionsController: onInit');
    super.onInit();
  }

  @override
  void onReady() {
    debugPrint('✨ TransactionsController: onReady — starting fetch');
    super.onReady();
    debounce(
      searchQuery,
      (_) => fetchExpenses(reset: true),
      time: const Duration(milliseconds: 400),
    );
    final wallets = walletsController;
    if (wallets != null) {
      var shownWallet = wallets.activeWalletId;
      ever(wallets.activeWallet, (_) {
        // The map is replaced on every wallet reload; only a different wallet needs new rows.
        if (wallets.activeWalletId == shownWallet) return;
        shownWallet = wallets.activeWalletId;
        fetchExpenses(reset: true);
      });
    }
    fetchExpenses();
  }

  void setFilter(String filter) {
    transactionFilter.value = filter;
    fetchExpenses(reset: true);
  }

  int get activeFilterCount => [
        filterStart.value ?? filterEnd.value,
        filterCategoryId.value,
        filterPaymentMethod.value,
        filterMinAmount.value ?? filterMaxAmount.value,
        sort.value == '-date' ? null : sort.value,
      ].where((v) => v != null).length;

  void applyFilters({
    required String sortValue,
    DateTime? start,
    DateTime? end,
    String? categoryId,
    String? paymentMethod,
    double? minAmount,
    double? maxAmount,
  }) {
    sort.value = sortValue;
    filterStart.value = start;
    filterEnd.value = end;
    filterCategoryId.value = categoryId;
    filterPaymentMethod.value = paymentMethod;
    filterMinAmount.value = minAmount;
    filterMaxAmount.value = maxAmount;
    fetchExpenses(reset: true);
  }

  void clearFilters() => applyFilters(sortValue: '-date');

  Future<void> loadCategories() async {
    if (categories.isNotEmpty) return;
    try {
      final data = await repository.getCategories();
      categories.assignAll(data.map((c) => Map<String, dynamic>.from(c as Map)));
    } catch (_) {}
  }

  Map<String, dynamic> _filters() {
    final type = transactionFilter.value;
    final end = filterEnd.value;
    final search = searchQuery.value.trim();
    return {
      if (type == 'Income') 'type': 'credit',
      if (type == 'Expenses') 'type': 'debit',
      if (filterStart.value != null) 'start_date': filterStart.value!.toIso8601String(),
      // Inclusive: the whole end day.
      if (end != null) 'end_date': DateTime(end.year, end.month, end.day, 23, 59, 59).toIso8601String(),
      'category_id': ?filterCategoryId.value,
      'payment_method': ?filterPaymentMethod.value,
      'min_amount': ?filterMinAmount.value,
      'max_amount': ?filterMaxAmount.value,
      if (search.isNotEmpty) 'search': search,
      'sort': sort.value,
    };
  }

  /// [reset] reloads from the top with the current filters; otherwise loads the
  /// next page (D3). A reset wins over any page still loading.
  Future<void> fetchExpenses({bool reset = true}) async {
    if (!reset && (_isFetching || !hasMore.value)) return;
    final generation = reset ? ++_generation : _generation;
    _isFetching = true;

    if (reset) {
      isLoading.value = true;
      expenses.clear();
      filteredExpenses.clear();
      hasMore.value = true;
    }

    try {
      final data = await walletsRepository.getTransactions(
        walletId: walletsController?.activeWalletId,
        skip: expenses.length,
        limit: _limit,
        filters: _filters(),
      );
      if (isClosed || generation != _generation) return;
      expenses.addAll(data);
      filteredExpenses.assignAll(expenses);
      hasMore.value = data.length >= _limit;
    } catch (e) {
      if (!isClosed && generation == _generation) {
        hasMore.value = false;
        Get.snackbar('Error', apiErrorMessage(e, fallback: 'Failed to load transactions'));
      }
    } finally {
      if (generation == _generation) {
        _isFetching = false;
        if (!isClosed) isLoading.value = false;
      }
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
        filteredExpenses.assignAll(expenses);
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

      final scan = localImagePath == null ? null : await _uploadBillForExpense(id, localImagePath);

      _navigateToDashboardHome();
      Get.snackbar('Success', 'Expense updated successfully!');
      if (scan != null) _offerBillScan(id, data, scan);

      // Run refreshes in background without awaiting
      try {
        fetchExpenses(reset: true);
        walletsController?.fetchWallets();
      } catch (e) {
        debugPrint('⚠️ Background refresh error: $e');
      }
    } catch (e) {
      Get.snackbar('Error', apiErrorMessage(e, fallback: 'Failed to update expense'));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> addExpense(
    Map<String, dynamic> data, {
    String? localImagePath,
  }) async {
    isLoading.value = true;
    final externalId = data['external_id']?.toString();
    try {
      final newExpense = await repository.createExpense(data);
      if (externalId != null) await Get.find<SmsService>().dismissPending(externalId);

      final newId = (newExpense['_id'] ?? newExpense['id']).toString();
      final scan = localImagePath == null ? null : await _uploadBillForExpense(newId, localImagePath);

      _navigateToDashboardHome();
      Get.snackbar('Success', 'Expense logged successfully!');
      if (scan != null) _offerBillScan(newId, data, scan);

      // Run refreshes in background
      try {
        fetchExpenses(reset: true);
        walletsController?.fetchWallets();
      } catch (e) {
        debugPrint('⚠️ Background refresh error: $e');
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 409 && externalId != null) {
        // That bank SMS was already saved, so drop the card.
        await Get.find<SmsService>().dismissPending(externalId);
        _navigateToDashboardHome();
        Get.snackbar('Already added', 'This payment is already in your expenses.');
      } else {
        Get.snackbar('Error', apiErrorMessage(e, fallback: 'Failed to save expense'));
      }
    } catch (e) {
      Get.snackbar('Error', 'Failed to save expense');
    } finally {
      isLoading.value = false;
    }
  }

  /// Pops all routes on top of the dashboard and switches the bottom nav to
  /// tab 0 (Home), so the user cannot swipe/tap back into the expense form.
  void _navigateToDashboardHome() {
    // isFirst: never pop the last page, which would leave a blank screen.
    Get.until((route) => route.isFirst || route.settings.name == Routes.DASHBOARD);
    final dashboardController = Get.find<DashboardController>();
    dashboardController.changeTab(0);
  }

  /// Uploads the bill. Returns what the server read from it (amount, merchant), if anything.
  Future<({double amount, String merchant})?> _uploadBillForExpense(
    String expenseId,
    String filePath,
  ) async {
    isUploadingBill.value = true;
    try {
      final result = await repository.uploadBill(expenseId, filePath);
      if (result['scan_limit_reached'] == true) {
        Get.snackbar(
          'Bill photo saved',
          "You've used this month's free bill scans, so enter the details yourself. Flux Pro scans without limits.",
          mainButton: TextButton(onPressed: () => Get.toNamed(Routes.PRO), child: const Text('Flux Pro')),
          duration: const Duration(seconds: 6),
        );
      }
      final scan = result['ocr_suggestions'];
      if (scan is Map) {
        final amount = (scan['amount'] as num?)?.toDouble() ?? 0;
        final merchant = scan['merchant']?.toString().trim() ?? '';
        if (amount > 0 || merchant.isNotEmpty) return (amount: amount, merchant: merchant);
      }
    } catch (_) {
      Get.snackbar('Warning', 'The expense is saved, but the bill photo could not be uploaded.');
    } finally {
      isUploadingBill.value = false;
    }
    return null;
  }

  /// The bill scan is only a suggestion: Apply saves it onto the expense (PRD 4.3.6).
  void _offerBillScan(
    String expenseId,
    Map<String, dynamic> saved,
    ({double amount, String merchant}) scan,
  ) {
    final symbol = Get.find<SettingsService>().symbol;
    final parts = [
      if (scan.amount > 0) '$symbol${scan.amount.toStringAsFixed(2)}',
      if (scan.merchant.isNotEmpty) 'at ${scan.merchant}',
    ];
    Get.snackbar(
      'Read from your bill',
      parts.join(' '),
      snackPosition: SnackPosition.TOP,
      duration: const Duration(seconds: 8),
      mainButton: TextButton(
        onPressed: () {
          Get.closeCurrentSnackbar();
          _applyBillScan(expenseId, saved, scan);
        },
        child: const Text('Apply', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }

  Future<void> _applyBillScan(
    String expenseId,
    Map<String, dynamic> saved,
    ({double amount, String merchant}) scan,
  ) async {
    // Same fields as the save, minus the schedule (resending it would move the next date).
    final body = Map<String, dynamic>.from(saved)
      ..remove('recurrence')
      ..remove('external_id');
    if (scan.amount > 0) body['amount'] = scan.amount;
    if (scan.merchant.isNotEmpty) body['title'] = scan.merchant;
    try {
      await repository.updateExpense(expenseId, body);
      Get.snackbar('Updated', 'The expense now uses the details from the bill.');
      fetchExpenses(reset: true);
      walletsController?.fetchWallets();
    } catch (e) {
      Get.snackbar('Error', apiErrorMessage(e, fallback: 'Could not apply the bill details.'));
    }
  }

  Future<void> deleteExpense(String id) async {
    try {
      await repository.deleteExpense(id);
      // List rows are wallet transactions, which point at the expense by reference_id.
      expenses.removeWhere((item) => item['_id'] == id || item['reference_id'] == id);
      filteredExpenses.assignAll(expenses);
      walletsController?.fetchWallets();
      Get.snackbar(
        'Deleted',
        'Restore it from Settings → Recently Deleted within 30 days.',
      );
    } catch (e) {
      Get.snackbar('Error', apiErrorMessage(e, fallback: 'Could not delete expense'));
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
    String? recurrenceCycle,
    String? externalId,
    String? walletId,
    String? editingExpenseId,
    String? localImagePath,
    bool removeExistingBill = false,
  }) async {
    if (isLoading.value) {
      debugPrint('🚫 TransactionsController: Submission already in progress, ignoring...');
      return;
    }

    final amount = double.tryParse(amountText.trim());
    if (amount == null || amount <= 0 || title.isEmpty || categoryId == null) {
      Get.snackbar(
        'Missing Fields',
        'Enter an amount above zero, a title, and pick a category.',
        colorText: Colors.white,
        backgroundColor: Colors.red,
      );
      return;
    }

    final expenseData = {
      'title': title,
      'amount': amount,
      'category_id': categoryId,
      'date': selectedDate.toIso8601String(),
      'payment_method': selectedPaymentMethod,
      'note': notes,
      'is_recurring': isRecurring,
      if (isRecurring && recurrenceCycle != null) 'recurrence': {'cycle': recurrenceCycle},
      if (!isEditMode && externalId != null) 'external_id': externalId,
      'wallet_id': ?walletId,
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
          'You can restore it from Settings → Recently Deleted for 30 days.',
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
    debugPrint('🗑️ TransactionsController: onClose — cleaning up');
    expenses.clear();
    filteredExpenses.clear();
    selectedExpense.value = null;
    super.onClose();
  }
}

typedef ExpenseController = TransactionsController;
