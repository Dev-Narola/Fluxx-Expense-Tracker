import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'wallets_controller.dart';

class AddWalletController extends GetxController {
  final walletsController = Get.find<WalletsController>();
  
  final nameController = TextEditingController();
  final balanceController = TextEditingController(text: '0');
  
  final selectedType = 'Bank'.obs;
  final includeInNetWorth = true.obs;
  final isDirectSync = false.obs;

  @override
  void onClose() {
    nameController.dispose();
    balanceController.dispose();
    super.onClose();
  }

  void setType(String type) => selectedType.value = type;
  void setIncludeInNetWorth(bool val) => includeInNetWorth.value = val;
  void setIsDirectSync(bool val) => isDirectSync.value = val;

  void saveWallet() {
    if (nameController.text.isEmpty) {
      Get.snackbar('Required', 'Please enter a wallet name');
      return;
    }
    final balance = double.tryParse(balanceController.text) ?? 0.0;
    walletsController.createWallet(
      name: nameController.text,
      type: selectedType.value,
      initialBalance: balance,
      includeInNetWorth: includeInNetWorth.value,
      isDirectSync: isDirectSync.value,
    );
  }
}
