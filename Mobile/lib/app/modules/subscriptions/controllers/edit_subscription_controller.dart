import 'package:flutter/material.dart';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:get/get.dart';
import '../../budget/controllers/budget_controller.dart';
import '../controllers/subscriptions_controller.dart';
import '../views/widgets/subscription_options.dart';

class EditSubscriptionController extends GetxController {
  final SubscriptionController subscriptionController;
  final CategoryController categoryController;

  EditSubscriptionController({
    required this.subscriptionController,
    required this.categoryController,
  });

  late TextEditingController nameCtrl;
  late TextEditingController amountCtrl;
  late TextEditingController notesCtrl;
  late TextEditingController customIntervalCtrl;

  final billingCycle = 'MONTHLY'.obs;
  final customUnit = 'MONTHS'.obs;
  final autoDeduct = true.obs;
  final startDate = DateTime.now().obs;
  final selectedCategoryId = RxnString();
  final isCategoriesExpanded = false.obs;
  final isTrial = false.obs;
  final trialEndDate = DateTime.now().add(const Duration(days: 7)).obs;
  final reminderDays = <int>[...defaultReminderDays].obs;
  /// The wallet auto-payments come from. Starts on the active wallet.
  final walletId = RxnString(WalletPicker.initialWalletId);
  
  String? subId;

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
    subId = Get.arguments as String?;
    final sub = subscriptionController.subscriptions.firstWhereOrNull(
      (s) => s['_id'] == subId,
    );

    nameCtrl = TextEditingController(text: sub?['name'] ?? '');
    amountCtrl = TextEditingController(text: sub?['amount']?.toString() ?? '');
    notesCtrl = TextEditingController(text: sub?['notes'] ?? '');

    billingCycle.value = sub?['cycle']?.toString().split('.').last.toUpperCase() ?? 'MONTHLY';

    int cycleDays = sub?['cycle_days'] ?? 1;
    if (cycleDays % 30 == 0) {
      customIntervalCtrl = TextEditingController(text: (cycleDays ~/ 30).toString());
      customUnit.value = 'MONTHS';
    } else if (cycleDays % 7 == 0) {
      customIntervalCtrl = TextEditingController(text: (cycleDays ~/ 7).toString());
      customUnit.value = 'WEEKS';
    } else {
      customIntervalCtrl = TextEditingController(text: cycleDays.toString());
      customUnit.value = 'DAYS';
    }

    autoDeduct.value = sub?['auto_deduct'] ?? true;
    startDate.value = sub?['start_date'] != null
        ? DateTime.parse(sub!['start_date'])
        : DateTime.now();
    selectedCategoryId.value = sub?['category_id'];
    readSubscriptionOptions(sub, isTrial: isTrial, trialEndDate: trialEndDate, reminderDays: reminderDays);
    walletId.value = sub?['wallet_id']?.toString() ?? walletId.value;

    if (categoryController.categories.isEmpty) {
      categoryController.fetchCategories();
    }
  }

  @override
  void onClose() {
    nameCtrl.dispose();
    amountCtrl.dispose();
    notesCtrl.dispose();
    customIntervalCtrl.dispose();
    super.onClose();
  }

  void toggleCategoriesExpanded() {
    isCategoriesExpanded.value = !isCategoriesExpanded.value;
  }

  void setBillingCycle(String cycle) {
    billingCycle.value = cycle;
  }

  void setCustomUnit(String unit) {
    customUnit.value = unit;
  }

  void setAutoDeduct(bool value) {
    autoDeduct.value = value;
  }

  void setStartDate(DateTime date) {
    startDate.value = date;
  }

  void setSelectedCategory(String catId) {
    selectedCategoryId.value = catId;
  }

  void submit() {
    final amount = double.tryParse(amountCtrl.text.trim());
    if (nameCtrl.text.trim().isEmpty ||
        amount == null ||
        amount <= 0 ||
        selectedCategoryId.value == null) {
      Get.snackbar(
        "Missing Info",
        "Please provide a name, amount, and category.",
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    if (subId == null) return;

    int? cycleDays;
    if (billingCycle.value == 'CUSTOM') {
      int interval = int.tryParse(customIntervalCtrl.text) ?? 1;
      if (customUnit.value == 'DAYS') {
        cycleDays = interval;
      } else if (customUnit.value == 'WEEKS') {
        cycleDays = interval * 7;
      } else if (customUnit.value == 'MONTHS') {
        cycleDays = interval * 30;
      }
    }

    subscriptionController.updateSubscription(subId!, {
      'name': nameCtrl.text.trim(),
      'amount': amount,
      'cycle': billingCycle.value.toLowerCase(),
      'cycle_days': cycleDays,
      'start_date': startDate.value.toIso8601String(),
      'auto_deduct': autoDeduct.value,
      'category_id': selectedCategoryId.value,
      'notes': notesCtrl.text,
      if (autoDeduct.value) 'wallet_id': ?WalletPicker.chosen(walletId),
      ...subscriptionOptionsPayload(
        isTrial: isTrial.value,
        trialEndDate: trialEndDate.value,
        reminderDays: reminderDays,
      ),
    });
  }
}
