import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/services/sms_service.dart' as flux_sms;

class DashboardController extends GetxController {
  final currentIndex = 0.obs;
  final homePageCurrentIndex = 0.obs;
  late PageController pageController;

  @override
  void onInit() {
    debugPrint('⚡ DashboardController: onInit');
    super.onInit();
    pageController = PageController();
  }

  @override
  void onReady() {
    debugPrint('✨ DashboardController: onReady');
    super.onReady();
    
    final smsService = Get.find<flux_sms.SmsService>();
    smsService.requestPermissionAndStart();

    // Check initially
    _checkAndShowSmsSnackbar(smsService);

    // Listen to changes
    ever(smsService.pendingTransactions, (_) {
      _checkAndShowSmsSnackbar(smsService);
    });
  }

  void _checkAndShowSmsSnackbar(flux_sms.SmsService smsService) {
    bool isSmsTransaction = smsService.pendingTransactions.isNotEmpty;
    
    if (isSmsTransaction && !Get.isSnackbarOpen) {
      final tx = smsService.pendingTransactions.first;
      String smsAmount = tx.amount.toString();
      String smsVendor = tx.category; // Assuming category is holding the parsed vendor info

      Get.snackbar(
        "Transaction Detected",
        "", // Using messageText for custom layout
        snackPosition: SnackPosition.TOP,
        duration: null, // Persistent
        backgroundColor: Colors.white,
        colorText: Colors.black,
        margin: const EdgeInsets.all(16),
        boxShadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
        isDismissible: false,
        messageText: Row(
          children: [
            Expanded(
              child: Text(
                "Amount: $smsAmount from $smsVendor",
                style: const TextStyle(color: Colors.black87),
              ),
            ),
            TextButton(
              onPressed: () {
                Get.back(); // Immediately close snackbar
                if (smsService.pendingTransactions.isNotEmpty) {
                  smsService.dismissPending(tx.id);
                }
              },
              child: const Text(
                "DISMISS",
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        mainButton: TextButton(
          onPressed: () {
            // Navigate to Add Expense screen, passing data as GetX arguments
            Get.toNamed('/add-expense', arguments: {
              'amount': smsAmount,
              'vendor': smsVendor,
            });
            // (In this specific app, you might use Routes.ADD_TRANSACTION instead of '/add-expense',
            // but matching the requested dummy route).
          },
          child: const Text(
            "ADD",
            style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
      );
    }
  }

  void changeTab(int index) {
    debugPrint('DashboardController: Changing tab to $index');
    currentIndex.value = index;
  }

  void changeHomePage(int index) {
    homePageCurrentIndex.value = index;
  }

  @override
  void onClose() {
    debugPrint('🗑️ DashboardController: onClose');
    pageController.dispose();
    super.onClose();
  }
}
