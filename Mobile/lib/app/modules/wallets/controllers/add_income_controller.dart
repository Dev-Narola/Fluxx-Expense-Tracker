import 'package:flutter/material.dart';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:get/get.dart';

import '../controllers/wallets_controller.dart';

/// Add income, or edit one when opened with `{'income_id': id}` (C4).
class AddIncomeController extends GetxController {
  final WalletController walletController;

  AddIncomeController({required this.walletController});

  final titleController = TextEditingController();
  final amountController = TextEditingController();
  final notesController = TextEditingController();

  final selectedSource = 'Salary'.obs;
  final selectedTransactionType = 'upi'.obs;
  final selectedDate = DateTime.now().obs;

  /// Recurring salary (C3): repeats on this day every month.
  final isRecurring = false.obs;
  final recurrenceDay = DateTime.now().day.obs;

  /// Which wallet receives it. Starts on the active wallet.
  final walletId = RxnString(WalletPicker.initialWalletId);

  final isLoadingIncome = false.obs;
  String? editingId;
  bool get isEditMode => editingId != null;

  static const sources = ['Salary', 'Freelance', 'Business', 'Bonus', 'Investment', 'Gift', 'Other'];

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    if (args is Map && args['income_id'] != null) {
      editingId = args['income_id'].toString();
      _load(editingId!);
    }
  }

  @override
  void onClose() {
    titleController.dispose();
    amountController.dispose();
    notesController.dispose();
    super.onClose();
  }

  Future<void> _load(String id) async {
    isLoadingIncome.value = true;
    try {
      final income = await walletController.repository.getIncome(id);
      titleController.text = income['title']?.toString() ?? '';
      final amount = (income['amount'] as num?)?.toDouble();
      amountController.text = amount == null
          ? ''
          : (amount == amount.roundToDouble() ? amount.toStringAsFixed(0) : amount.toString());
      notesController.text = income['note']?.toString() ?? '';
      final source = income['source']?.toString() ?? 'other';
      selectedSource.value = sources.firstWhere(
        (s) => s.toLowerCase() == source,
        orElse: () => 'Other',
      );
      selectedTransactionType.value = income['transaction_type']?.toString() ?? 'upi';
      final date = DateTime.tryParse(income['date']?.toString() ?? '');
      if (date != null) selectedDate.value = date.toLocal();
      walletId.value = income['wallet_id']?.toString() ?? walletId.value;
      isRecurring.value = income['is_recurring'] == true;
      recurrenceDay.value = (income['recurrence_day'] as num?)?.toInt() ?? selectedDate.value.day;
    } catch (_) {
      Get.back();
      Get.snackbar('Error', 'Could not load this income.');
    } finally {
      isLoadingIncome.value = false;
    }
  }

  void setSource(String source) => selectedSource.value = source;
  void setTransactionType(String type) => selectedTransactionType.value = type;
  void setRecurring(bool value) => isRecurring.value = value;
  void setRecurrenceDay(int day) => recurrenceDay.value = day;

  Future<void> pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate.value,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
    );
    if (picked != null) {
      selectedDate.value = picked;
      if (!isRecurring.value) recurrenceDay.value = picked.day;
    }
  }

  Future<void> save() async {
    final saved = await walletController.saveIncome(
      incomeId: editingId,
      title: titleController.text,
      amountText: amountController.text,
      source: selectedSource.value,
      transactionType: selectedTransactionType.value,
      date: selectedDate.value,
      note: notesController.text,
      isRecurring: isRecurring.value,
      recurrenceDay: recurrenceDay.value,
      walletId: WalletPicker.chosen(walletId),
    );
    if (!saved) return;
    Get.back();
    Get.snackbar(
      'Saved',
      isEditMode ? 'Income updated' : 'Income added to your wallet',
      snackPosition: SnackPosition.BOTTOM,
    );
  }
}
