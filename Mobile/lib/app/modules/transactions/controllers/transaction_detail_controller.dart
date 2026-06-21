import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../budget/controllers/budget_controller.dart';
import '../controllers/transactions_controller.dart';

class TransactionDetailController extends GetxController {
  final TransactionsController expenseController;
  final BudgetController categoryController;

  TransactionDetailController({
    required this.expenseController,
    required this.categoryController,
  });

  String? expenseId;

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    if (args != null) {
      expenseId = args.toString();
    }
  }

  @override
  void onReady() {
    super.onReady();
    if (expenseId != null) {
      expenseController.selectedExpense.value = null;
      expenseController.fetchExpenseDetail(expenseId!);
    }
  }

  void confirmDelete(BuildContext context) {
    if (expenseId == null) return;
    
    Get.defaultDialog(
      backgroundColor: const Color(0xFF1E1E1E),
      title: "Delete Transaction",
      titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      middleText: "This action cannot be undone. Are you sure you want to remove this record?",
      middleTextStyle: const TextStyle(color: Colors.white70),
      textCancel: "Keep It",
      cancelTextColor: Colors.white,
      textConfirm: "Delete",
      confirmTextColor: Colors.black,
      buttonColor: const Color(0xFFFFB4AB),
      onConfirm: () async {
        Get.back();
        await expenseController.deleteExpense(expenseId!);
        Get.back();
      },
    );
  }
}
