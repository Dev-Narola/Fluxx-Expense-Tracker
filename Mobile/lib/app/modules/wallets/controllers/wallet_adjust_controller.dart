import 'package:flutter/material.dart';
import 'package:flux/app/core/utils/api_error.dart';
import 'package:get/get.dart';
import '../controllers/wallets_controller.dart';

class WalletAdjustController extends GetxController {
  final WalletController walletController;

  WalletAdjustController({required this.walletController});

  final amountController = TextEditingController();
  final pinController = TextEditingController();
  final reasonController = TextEditingController();

  @override
  void onClose() {
    amountController.dispose();
    pinController.dispose();
    reasonController.dispose();
    super.onClose();
  }

  Future<void> adjustBalance() async {
    if (amountController.text.isEmpty ||
        pinController.text.isEmpty ||
        reasonController.text.isEmpty) {
      Get.snackbar(
        "Error",
        "Please fill required fields",
        colorText: Colors.white,
      );
      return;
    }

    walletController.isLoading.value = true;
    try {
      await walletController.repository.adjustBalance({
        'new_balance': double.parse(amountController.text),
        'pin': pinController.text,
        'reason': reasonController.text,
        'wallet_id': ?walletController.activeWalletId,
      });

      await walletController.fetchWallets();
      Get.back();
      Get.snackbar(
        "Success",
        "Balance adjusted securely.",
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
    } catch (e) {
      Get.snackbar(
        "Error",
        apiErrorMessage(e, fallback: "Invalid PIN or failed to adjust"),
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      walletController.isLoading.value = false;
    }
  }
}
