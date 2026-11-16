import 'package:flutter/material.dart';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:get/get.dart';
import '../controllers/subscriptions_controller.dart';
import '../../budget/controllers/budget_controller.dart';
import '../views/widgets/subscription_options.dart';

class AddSubscriptionController extends GetxController {
  final SubscriptionsController subscriptionsController;
  final BudgetController budgetController;

  AddSubscriptionController({
    required this.subscriptionsController,
    required this.budgetController,
  });

  final nameController = TextEditingController();
  final amountController = TextEditingController();
  final notesController = TextEditingController();
  final customIntervalController = TextEditingController(text: '1');

  final billingCycle = 'MONTHLY'.obs;
  final customUnit = 'DAYS'.obs;
  final autoDeduct = true.obs;
  final startDate = DateTime.now().obs;
  final selectedCategoryId = RxnString();
  final isCategoriesExpanded = false.obs;
  final isTrial = false.obs;
  final trialEndDate = DateTime.now().add(const Duration(days: 7)).obs;
  final reminderDays = <int>[...defaultReminderDays].obs;
  /// The wallet auto-payments come from. Starts on the active wallet.
  final walletId = RxnString(WalletPicker.initialWalletId);

  final isEditMode = false.obs;
  String? editingSubscriptionId;

  final List<Map<String, String>> cycles = [
    {'label': 'Monthly', 'value': 'MONTHLY'},
    {'label': 'Yearly', 'value': 'YEARLY'},
    {'label': 'Weekly', 'value': 'WEEKLY'},
    {'label': 'Daily', 'value': 'DAILY'},
    {'label': 'Custom...', 'value': 'CUSTOM'},
  ];

  @override
  void onInit() {
    super.onInit();
    if (budgetController.categories.isEmpty) {
      budgetController.fetchCategories();
    }
    _initializeForm();
  }

  void _initializeForm() {
    final dynamic args = Get.arguments;
    if (args is String && args.isNotEmpty) {
      isEditMode.value = true;
      editingSubscriptionId = args;
      final sub = subscriptionsController.subscriptions.firstWhereOrNull(
        (s) => s['_id'] == args,
      );
      if (sub != null) {
        populateForm(sub);
      }
    }
  }

  void populateForm(Map<String, dynamic> sub) {
    nameController.text = sub['name'] ?? '';
    amountController.text = sub['amount']?.toString() ?? '';
    notesController.text = sub['notes'] ?? '';

    final rawCycle = sub['cycle']?.toString().split('.').last.toUpperCase() ?? 'MONTHLY';
    billingCycle.value = rawCycle;

    int cycleDays = sub['cycle_days'] ?? 1;
    if (cycleDays % 30 == 0) {
      customIntervalController.text = (cycleDays ~/ 30).toString();
      customUnit.value = 'MONTHS';
    } else if (cycleDays % 7 == 0) {
      customIntervalController.text = (cycleDays ~/ 7).toString();
      customUnit.value = 'WEEKS';
    } else {
      customIntervalController.text = cycleDays.toString();
      customUnit.value = 'DAYS';
    }

    autoDeduct.value = sub['auto_deduct'] ?? true;
    if (sub['start_date'] != null) {
      startDate.value = DateTime.parse(sub['start_date']);
    }
    selectedCategoryId.value = sub['category_id']?.toString();
    readSubscriptionOptions(sub, isTrial: isTrial, trialEndDate: trialEndDate, reminderDays: reminderDays);
    walletId.value = sub['wallet_id']?.toString() ?? walletId.value;
  }

  @override
  void onClose() {
    nameController.dispose();
    amountController.dispose();
    notesController.dispose();
    customIntervalController.dispose();
    super.onClose();
  }

  void toggleCategoriesExpanded() => isCategoriesExpanded.toggle();
  void selectCategory(String id) => selectedCategoryId.value = id;
  void setBillingCycle(String cycle) => billingCycle.value = cycle;
  void setCustomUnit(String unit) => customUnit.value = unit;
  void setAutoDeduct(bool val) => autoDeduct.value = val;
  void setStartDate(DateTime date) => startDate.value = date;

  Future<void> selectStartDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: startDate.value,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      startDate.value = picked;
    }
  }

  void submit() {
    final amount = double.tryParse(amountController.text.trim());
    if (nameController.text.trim().isEmpty ||
        amount == null ||
        amount <= 0 ||
        selectedCategoryId.value == null) {
      Get.snackbar(
        "Missing Info",
        "Please provide a name, amount, and category.",
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    int? cycleDays;
    if (billingCycle.value == 'CUSTOM') {
      int interval = int.tryParse(customIntervalController.text) ?? 1;
      if (customUnit.value == 'DAYS') {
        cycleDays = interval;
      } else if (customUnit.value == 'WEEKS') {
        cycleDays = interval * 7;
      } else if (customUnit.value == 'MONTHS') {
        cycleDays = interval * 30;
      }
    }

    final data = {
      'name': nameController.text.trim(),
      'amount': amount,
      'cycle': billingCycle.value.toLowerCase(),
      'cycle_days': cycleDays,
      'start_date': startDate.value.toIso8601String(),
      'auto_deduct': autoDeduct.value,
      'category_id': selectedCategoryId.value,
      'notes': notesController.text,
      if (autoDeduct.value) 'wallet_id': ?WalletPicker.chosen(walletId),
      ...subscriptionOptionsPayload(
        isTrial: isTrial.value,
        trialEndDate: trialEndDate.value,
        reminderDays: reminderDays,
      ),
    };

    if (isEditMode.value && editingSubscriptionId != null) {
      subscriptionsController.updateSubscription(editingSubscriptionId!, data);
    } else {
      subscriptionsController.addSubscription(data);
    }
  }
}
