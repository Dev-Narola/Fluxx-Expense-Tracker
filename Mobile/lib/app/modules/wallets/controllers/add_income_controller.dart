import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/wallets_controller.dart';

class AddIncomeController extends GetxController {
  final WalletController walletController;

  AddIncomeController({required this.walletController});

  final amountController = TextEditingController();
  final notesController = TextEditingController();

  @override
  void onInit() {
    debugPrint('⚡ AddIncomeController: onInit');
    super.onInit();
  }

  @override
  void onReady() {
    debugPrint('✨ AddIncomeController: onReady');
    super.onReady();
  }

  final selectedSource = 'Salary'.obs;
  final selectedTransactionType = 'upi'.obs;
  final selectedDate = DateTime.now().obs;

  @override
  void onClose() {
    debugPrint('🗑️ AddIncomeController: onClose');
    amountController.dispose();
    notesController.dispose();
    super.onClose();
  }

  void setSource(String source) => selectedSource.value = source;
  void setTransactionType(String type) => selectedTransactionType.value = type;

  Future<void> pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate.value,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
    );
    if (picked != null) {
      selectedDate.value = picked;
    }
  }

  Future<void> save() async {
    if (amountController.text.isEmpty) {
      Get.snackbar(
        'Required',
        'Please enter an amount',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    try {
      await walletController.saveIncome(
        title: selectedSource.value,
        amountText: amountController.text,
        source: selectedSource.value,
        transactionType: selectedTransactionType.value,
        date: selectedDate.value,
        note: notesController.text,
      );
      Get.back();
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to save income',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }
}
