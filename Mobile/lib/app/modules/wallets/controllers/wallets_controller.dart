import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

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

  void changePeriod(int days) {
    selectedPeriodDays.value = days;
  }

  final threshold = 500.0;
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();
  bool _notificationsReady = false;
  bool _notificationsAllowed = false;

  @override
  void onInit() {
    debugPrint('⚡ WalletsController: onInit');
    super.onInit();
  }

  @override
  void onReady() {
    debugPrint('✨ WalletsController: onReady');
    super.onReady();
    _initNotifications();
    fetchWallets();
  }

  Future<void> _initNotifications() async {
    try {
      const initializationSettingsAndroid = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const initializationSettings = InitializationSettings(
        android: initializationSettingsAndroid,
      );

      await flutterLocalNotificationsPlugin.initialize(initializationSettings);

      final androidPlugin = flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      _notificationsAllowed =
          await androidPlugin?.requestNotificationsPermission() ?? true;
      _notificationsReady = true;
    } catch (_) {
      _notificationsReady = false;
      _notificationsAllowed = false;
    }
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

      await _fetchTransactionsInternal();

      if (balance.value < threshold) {
        await _triggerLowBalanceAlert(balance.value);
      }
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

  Future<void> _triggerLowBalanceAlert(double currentBalance) async {
    if (!_notificationsReady || !_notificationsAllowed) {
      return;
    }

    try {
      const androidPlatformChannelSpecifics = AndroidNotificationDetails(
        'flux_low_balance',
        'Low Balance Alerts',
        importance: Importance.max,
        priority: Priority.high,
      );
      const platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
      );

      await flutterLocalNotificationsPlugin.show(
        0,
        'Low Balance Warning',
        'Your wallet balance has fallen below Rs 500 '
            '(Current: Rs ${currentBalance.toStringAsFixed(2)}).',
        platformChannelSpecifics,
      );
    } catch (_) {}
  }

  Future<void> saveIncome({
    required String title,
    required String amountText,
    required String source,
    required String transactionType,
    required DateTime date,
    required String note,
  }) async {
    if (amountText.isEmpty) {
      Get.snackbar(
        'Required',
        'Please enter an amount',
        backgroundColor: Colors.red.withValues(alpha: 0.1),
        colorText: Colors.red,
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final amount = double.tryParse(amountText) ?? 0.0;
    if (amount <= 0) {
      return;
    }

    try {
      await repository.addIncome({
        'title': title,
        'amount': amount,
        'source': source.toLowerCase(),
        'transaction_type': transactionType,
        'date': date.toIso8601String(),
        'note': note,
      });
      await fetchWallets();
      Get.back();
      Get.snackbar(
        'Success',
        'Income of Rs $amount added to your wallet',
        backgroundColor: Colors.green.withValues(alpha: 0.1),
        colorText: Colors.green,
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (_) {
      Get.snackbar(
        'Error',
        'Failed to save income',
        backgroundColor: Colors.red.withValues(alpha: 0.1),
        colorText: Colors.red,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> updateIncomeAmount(String incomeId, double amount) async {
    try {
      await repository.updateIncome(incomeId, {'amount': amount});
      await Future.wait([fetchWallets(), _fetchTransactionsInternal()]);
      Get.snackbar('Updated', 'Income updated', snackPosition: SnackPosition.BOTTOM);
    } catch (_) {
      Get.snackbar('Error', 'Failed to update income', snackPosition: SnackPosition.BOTTOM);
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
