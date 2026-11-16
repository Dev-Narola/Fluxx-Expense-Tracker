import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/repository/wallets_repository.dart';

class WalletsController extends GetxController {
  WalletsController({required this.repository});

  final WalletsRepository repository;
  final wallets = <dynamic>[].obs;
  final balance = 0.0.obs;
  final incomeThisMonth = 0.0.obs;
  final spentThisMonth = 0.0.obs;
  final transactions = <dynamic>[].obs;
  final isLoading = false.obs;
  final selectedPeriodDays = 7.obs;
  /// Below the user's low-balance limit; the server sends the push itself (C1, C2).
  final isLow = false.obs;

  void changePeriod(int days) {
    selectedPeriodDays.value = days;
  }

  @override
  void onInit() {
    debugPrint('⚡ WalletsController: onInit');
    super.onInit();
  }

  @override
  void onReady() {
    debugPrint('✨ WalletsController: onReady');
    super.onReady();
    fetchWallets();
  }

  Future<void> fetchWallets() async {
    isLoading.value = true;
    try {
      final List<dynamic> fetchedWallets = await repository.getWalletsSummary();
      wallets.value = fetchedWallets;
      
      // Compute total balance across all wallets that are included in net worth
      double totalBalance = 0;
      double totalIncome = 0;
      double totalSpent = 0;
      
      for (var w in fetchedWallets) {
        if (w['include_in_net_worth'] == true) {
          totalBalance += (w['balance'] as num?)?.toDouble() ?? 0.0;
        }
        totalIncome += (w['income'] as num?)?.toDouble() ?? 0.0;
        totalSpent += (w['spent'] as num?)?.toDouble() ?? 0.0;
      }
      
      balance.value = totalBalance;
      incomeThisMonth.value = totalIncome;
      spentThisMonth.value = totalSpent;
      isLow.value = fetchedWallets.any((w) => w['is_low'] == true);

      await _fetchTransactionsInternal();
    } catch (e) {
      debugPrint('Error fetching wallets: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> createWallet({
    required String name,
    required String type,
    required double initialBalance,
    bool includeInNetWorth = true,
    bool isDirectSync = false,
  }) async {
    isLoading.value = true;
    try {
      await repository.createWallet({
        'name': name,
        'wallet_type': type.toLowerCase(),
        'initial_balance': initialBalance,
        'include_in_net_worth': includeInNetWorth,
        'is_direct_sync': isDirectSync,
      });
      await fetchWallets();
      Get.back();
      Get.snackbar(
        'Success',
        'Wallet "$name" created successfully',
        backgroundColor: Colors.green.withValues(alpha: 0.1),
        colorText: Colors.green,
      );
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to create wallet',
        backgroundColor: Colors.red.withValues(alpha: 0.1),
        colorText: Colors.red,
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchTransactions({String? walletId}) async {
    isLoading.value = true;
    try {
      await _fetchTransactionsInternal(walletId: walletId);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchTransactionsInternal({String? walletId}) async {
    try {
      transactions.value = await repository.getTransactions(walletId: walletId);
    } catch (_) {}
  }

  /// Adds income, or updates it when [incomeId] is set (C4). Returns true when saved;
  /// the form closes itself, then confirms (Get.back() would close a snackbar instead).
  Future<bool> saveIncome({
    String? incomeId,
    required String title,
    required String amountText,
    required String source,
    required String transactionType,
    required DateTime date,
    required String note,
    bool isRecurring = false,
    int? recurrenceDay,
  }) async {
    final amount = double.tryParse(amountText.trim());
    if (amount == null || amount <= 0) {
      Get.snackbar('Required', 'Enter an amount above zero.', snackPosition: SnackPosition.BOTTOM);
      return false;
    }

    final data = {
      'title': title.trim().isEmpty ? source : title.trim(),
      'amount': amount,
      'source': source.toLowerCase(),
      'transaction_type': transactionType,
      'date': date.toIso8601String(),
      'note': note,
      'is_recurring': isRecurring,
      if (isRecurring) 'recurrence_day': recurrenceDay ?? date.day,
    };

    isLoading.value = true;
    try {
      if (incomeId == null) {
        await repository.addIncome(data);
      } else {
        await repository.updateIncome(incomeId, data);
      }
      await fetchWallets();
      return true;
    } catch (e) {
      Get.snackbar(
        'Error',
        apiErrorMessage(e, fallback: 'Failed to save income'),
        backgroundColor: Colors.red.withValues(alpha: 0.1),
        colorText: Colors.red,
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteIncome(String incomeId) async {
    try {
      await repository.deleteIncome(incomeId);
      await Future.wait([fetchWallets(), _fetchTransactionsInternal()]);
      Get.snackbar('Deleted', 'Income removed', snackPosition: SnackPosition.BOTTOM);
    } catch (_) {
      Get.snackbar('Error', 'Failed to delete income', snackPosition: SnackPosition.BOTTOM);
    }
  }

  @override
  void onClose() {
    debugPrint('🗑️ WalletsController: onClose');
    transactions.clear();
    super.onClose();
  }
}

typedef WalletController = WalletsController;
