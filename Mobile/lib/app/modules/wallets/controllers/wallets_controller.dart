import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:flux/app/core/services/wallet_service.dart';
import 'package:flux/app/core/utils/api_error.dart';
import 'package:flux/repository/wallets_repository.dart';

class WalletsController extends GetxController {
  WalletsController({required this.repository});

  final WalletsRepository repository;
  final wallets = <dynamic>[].obs;
  // The active wallet's numbers: Home and the wallet screen show these.
  final balance = 0.0.obs;
  final incomeThisMonth = 0.0.obs;
  final spentThisMonth = 0.0.obs;
  // Across every wallet counted in net worth: the Manage Wallets card.
  final netWorth = 0.0.obs;
  final totalIncome = 0.0.obs;
  final totalSpent = 0.0.obs;

  /// The wallet the app is looking at. Home, the wallet screen and the
  /// transactions list follow it, and new entries are paid from it by default.
  final activeWallet = Rxn<Map<String, dynamic>>();
  String? get activeWalletId => activeWallet.value?['id']?.toString();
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
      
      double worth = 0, income = 0, spent = 0;
      for (var w in fetchedWallets) {
        if (w['include_in_net_worth'] == true) {
          worth += (w['balance'] as num?)?.toDouble() ?? 0.0;
        }
        income += (w['income'] as num?)?.toDouble() ?? 0.0;
        spent += (w['spent'] as num?)?.toDouble() ?? 0.0;
      }
      netWorth.value = worth;
      totalIncome.value = income;
      totalSpent.value = spent;
      _pickActiveWallet();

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
      transactions.value = await repository.getTransactions(walletId: walletId ?? activeWalletId);
    } catch (_) {}
  }

  /// The saved choice if that wallet still exists, else the default wallet.
  void _pickActiveWallet() {
    final saved = Get.find<WalletService>().activeWalletId.value;
    final pick = wallets.firstWhereOrNull((w) => w['id']?.toString() == saved) ??
        wallets.firstWhereOrNull((w) => w['is_default'] == true) ??
        wallets.firstOrNull;
    activeWallet.value = pick == null ? null : Map<String, dynamic>.from(pick as Map);
    balance.value = (pick?['balance'] as num?)?.toDouble() ?? 0.0;
    incomeThisMonth.value = (pick?['income'] as num?)?.toDouble() ?? 0.0;
    spentThisMonth.value = (pick?['spent'] as num?)?.toDouble() ?? 0.0;
    isLow.value = pick?['is_low'] == true;
  }

  /// Make [walletId] the wallet the app looks at, and remember it.
  Future<void> switchWallet(String walletId) async {
    Get.find<WalletService>().setActiveWallet(walletId);
    _pickActiveWallet();
    isLoading.value = true;
    try {
      await _fetchTransactionsInternal();
    } finally {
      isLoading.value = false;
    }
  }

  /// Returns true when saved.
  Future<bool> updateWallet(
    String walletId, {
    required String name,
    required String type,
    required bool includeInNetWorth,
  }) async {
    try {
      await repository.updateWallet(walletId, {
        'name': name.trim(),
        'wallet_type': type,
        'include_in_net_worth': includeInNetWorth,
      });
      await fetchWallets();
      return true;
    } catch (e) {
      Get.snackbar('Error', apiErrorMessage(e, fallback: 'Could not save the wallet.'));
      return false;
    }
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
    String? walletId,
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
      'wallet_id': ?walletId,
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

  Future<bool> deleteIncome(String incomeId) async {
    try {
      await repository.deleteIncome(incomeId);
      await Future.wait([fetchWallets(), _fetchTransactionsInternal()]);
      Get.snackbar('Deleted', 'Income removed', snackPosition: SnackPosition.BOTTOM);
      return true;
    } catch (e) {
      Get.snackbar('Error', apiErrorMessage(e, fallback: 'Failed to delete income'),
          snackPosition: SnackPosition.BOTTOM);
      return false;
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
