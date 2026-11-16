import 'package:flutter/material.dart';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../controllers/transactions_controller.dart';
import '../../budget/controllers/budget_controller.dart';
import 'package:flux/app/core/constants/colors.dart';

class AddTransactionController extends GetxController {
  final TransactionsController transactionsController;
  final BudgetController budgetController;

  AddTransactionController({
    required this.transactionsController,
    required this.budgetController,
  });

  final amountController = TextEditingController();
  final titleController = TextEditingController();
  final notesController = TextEditingController();

  final isCategoriesExpanded = false.obs;
  final selectedCategoryId = RxnString();
  final selectedPaymentMethod = 'card'.obs;
  final selectedDate = DateTime.now().obs;
  final isRecurring = false.obs;
  /// daily, weekly, monthly or yearly (D4).
  final recurrenceCycle = 'monthly'.obs;
  String? _loadedCycle;
  /// Set when the form came from a detected bank SMS (A6), so it can't be added twice.
  String? smsExternalId;
  /// Which wallet paid. Starts on the active wallet; an edit shows the expense's own.
  final walletId = RxnString(WalletPicker.initialWalletId);
  final localImagePath = RxnString();
  final existingBillUrl = RxnString();
  final shouldRemoveExistingBill = false.obs;

  final isEditMode = false.obs;
  final isInitializing = false.obs;
  String? editingExpenseId;

  @override
  void onInit() {
    debugPrint('⚡ AddTransactionController: onInit');
    super.onInit();
    _initializeForm();
  }

  @override
  void onReady() {
    debugPrint('✨ AddTransactionController: onReady');
    super.onReady();
  }

  @override
  void onClose() {
    debugPrint('🗑️ AddTransactionController: onClose');
    amountController.dispose();
    titleController.dispose();
    notesController.dispose();
    super.onClose();
  }

  Future<void> _initializeForm() async {
    final dynamic args = Get.arguments;

    if (args is String && args.isNotEmpty) {
      isEditMode.value = true;
      editingExpenseId = args;
      await loadExpenseForEditing(args);
      return;
    }

    if (args is Map && args['prefill'] == true) {
      _prefillFromSms(Map<String, dynamic>.from(args));
      return;
    }

    if (args is Map<String, dynamic>) {
      isEditMode.value = true;
      final id = (args['_id'] ?? args['id'])?.toString();
      editingExpenseId = id;
      populateForm(args);

      final needsFreshLoad =
          id != null &&
          (args['category_id'] is Map ||
              args['bill_url'] == null ||
              (args['note'] == null && args['notes'] == null));

      if (needsFreshLoad) {
        await loadExpenseForEditing(id);
      }
    }
  }

  void _prefillFromSms(Map<String, dynamic> args) {
    amountController.text = args['amount']?.toString() ?? '';
    titleController.text = args['title']?.toString() ?? '';
    selectedCategoryId.value = args['category_id']?.toString();
    final method = args['payment_method']?.toString();
    if (paymentMethods.contains(method)) selectedPaymentMethod.value = method!;
    final date = DateTime.tryParse(args['date']?.toString() ?? '');
    if (date != null) selectedDate.value = date.toLocal();
    smsExternalId = args['external_id']?.toString();
  }

  static const paymentMethods = ['upi', 'card', 'cash', 'netbanking', 'other'];

  Future<void> loadExpenseForEditing(String expenseId) async {
    isInitializing.value = true;
    try {
      final expense = await transactionsController.repository.getExpense(
        expenseId,
      );
      populateForm(expense);
    } catch (e) {
      Get.snackbar('Error', 'Failed to load expense details for editing.');
    } finally {
      isInitializing.value = false;
    }
  }

  void populateForm(Map<String, dynamic> expense) {
    final rawCategoryId = expense['category_id'];
    final rawPaymentMethod = expense['payment_method']
        ?.toString()
        .toLowerCase();

    amountController.text = (expense['amount'] ?? '').toString();
    titleController.text = expense['title']?.toString() ?? '';
    notesController.text =
        expense['note']?.toString() ?? expense['notes']?.toString() ?? '';

    selectedCategoryId.value = rawCategoryId is Map<String, dynamic>
        ? (rawCategoryId['_id'] ?? rawCategoryId['id'])?.toString()
        : rawCategoryId?.toString();

    selectedPaymentMethod.value = paymentMethods.contains(rawPaymentMethod)
        ? rawPaymentMethod!
        : 'card';

    walletId.value = expense['wallet_id']?.toString() ?? walletId.value;
    existingBillUrl.value = expense['bill_url']?.toString();
    shouldRemoveExistingBill.value = false;
    isRecurring.value = expense['is_recurring'] == true;
    final recurrence = expense['recurrence'];
    _loadedCycle = recurrence is Map ? recurrence['cycle']?.toString() : null;
    recurrenceCycle.value = _loadedCycle ?? 'monthly';

    final rawDate = expense['date']?.toString();
    if (rawDate != null && rawDate.isNotEmpty) {
      try {
        selectedDate.value = DateTime.parse(rawDate).toLocal();
      } catch (_) {
        selectedDate.value = DateTime.now();
      }
    }
  }

  void toggleCategoriesExpanded() => isCategoriesExpanded.toggle();
  void selectCategory(String id) => selectedCategoryId.value = id;
  void setPaymentMethod(String method) => selectedPaymentMethod.value = method;
  void toggleRecurring(bool val) => isRecurring.value = val;
  void setRecurrenceCycle(String cycle) => recurrenceCycle.value = cycle;

  void removeBill() {
    if (existingBillUrl.value != null && localImagePath.value == null) {
      shouldRemoveExistingBill.value = true;
    }
    localImagePath.value = null;
    existingBillUrl.value = null;
  }

  Future<void> pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1200,
      );
      if (pickedFile != null) {
        localImagePath.value = pickedFile.path;
        existingBillUrl.value = null;
        shouldRemoveExistingBill.value = true;
      }
    } catch (e) {
      Get.snackbar('Error', 'Failed to pick image: $e');
    }
  }

  Future<void> selectDate(BuildContext context) async {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate.value,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            brightness: isDark ? Brightness.dark : Brightness.light,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.primary,
              primary: AppColors.primary,
              onPrimary: AppColors.onPrimary,
              surface: isDark ? AppColors.darkSurface : AppColors.lightSurface,
              onSurface: isDark
                  ? AppColors.textDarkPrimary
                  : AppColors.textLightPrimary,
              brightness: isDark ? Brightness.dark : Brightness.light,
            ), dialogTheme: DialogThemeData(backgroundColor: isDark
                ? AppColors.darkSurface
                : AppColors.lightSurface),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != selectedDate.value) {
      selectedDate.value = picked;
    }
  }

  /// Resets all form fields to their default state.
  void clearForm() {
    amountController.clear();
    titleController.clear();
    notesController.clear();
    selectedCategoryId.value = null;
    selectedPaymentMethod.value = 'card';
    selectedDate.value = DateTime.now();
    isRecurring.value = false;
    recurrenceCycle.value = 'monthly';
    _loadedCycle = null;
    smsExternalId = null;
    localImagePath.value = null;
    existingBillUrl.value = null;
    shouldRemoveExistingBill.value = false;
    isCategoriesExpanded.value = false;
    isEditMode.value = false;
    editingExpenseId = null;
  }

  Future<void> saveExpense() async {
    debugPrint('💾 AddTransactionController: Saving expense...');
    await transactionsController.submitExpenseForm(
      amountText: amountController.text,
      title: titleController.text.trim(),
      categoryId: selectedCategoryId.value,
      selectedDate: selectedDate.value,
      selectedPaymentMethod: selectedPaymentMethod.value,
      notes: notesController.text.trim(),
      isRecurring: isRecurring.value,
      // On edit, only send the cycle when it changed: sending it resets the next date.
      recurrenceCycle: isRecurring.value &&
              (!isEditMode.value || recurrenceCycle.value != _loadedCycle)
          ? recurrenceCycle.value
          : null,
      externalId: smsExternalId,
      walletId: WalletPicker.chosen(walletId),
      isEditMode: isEditMode.value,
      editingExpenseId: editingExpenseId,
      localImagePath: localImagePath.value,
      removeExistingBill: shouldRemoveExistingBill.value,
    );
    // Clear fields so if the user returns to this screen it starts fresh.
    if (!transactionsController.isLoading.value) {
      clearForm();
    }
  }
}
