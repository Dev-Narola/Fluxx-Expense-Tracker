import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../controllers/borrow_lend_controller.dart';
import 'package:flux/core/utils/id_utils.dart';
import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/core/utils/nav.dart';

class AddEntryController extends GetxController {
  final BorrowLendController borrowLendController;

  AddEntryController({required this.borrowLendController});

  final amountController = TextEditingController();
  final reasonController = TextEditingController();

  final direction = 'lent'.obs;
  final transactionDate = DateTime.now().obs;
  final dueDate = Rxn<DateTime>();
  final selectedContactId = RxnString();
  final sendSms = true.obs;

  @override
  void onInit() {
    super.onInit();
    amountController.addListener(() => update());
    final args = Get.arguments;
    if (args is Map) {
      selectedContactId.value = args['contactId']?.toString();
    } else if (args is String) {
      selectedContactId.value = args;
    }
  }

  @override
  void onClose() {
    amountController.dispose();
    reasonController.dispose();
    super.onClose();
  }

  Map<String, dynamic>? get selectedContact {
    for (final contact in borrowLendController.contacts) {
      if (IdUtils.safeId(contact) == selectedContactId.value) {
        return contact;
      }
    }
    return null;
  }

  void setDirection(String dir) => direction.value = dir;
  void toggleSendSms(bool val) => sendSms.value = val;

  Future<void> pickTransactionDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: transactionDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) transactionDate.value = picked;
  }

  Future<void> pickDueDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: dueDate.value ?? transactionDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) dueDate.value = picked;
  }

  void clearDueDate() => dueDate.value = null;

  Future<void> save() async {
    final amount = double.tryParse(amountController.text.trim());

    if (selectedContactId.value == null || amount == null || amount <= 0) {
      Get.snackbar(
        'Incomplete entry',
        'Select a contact and enter a valid amount.',
      );
      return;
    }

    final result = await borrowLendController.addEntry(
      {
        'contact_id': selectedContactId.value,
        'direction': direction.value,
        'amount': amount,
        'date': transactionDate.value.toUtc().toIso8601String(),
        'due_date': dueDate.value?.toUtc().toIso8601String(),
        'reason': reasonController.text.trim().isEmpty
            ? null
            : reasonController.text.trim(),
      },
      sendSms: sendSms.value,
    );

    if (result != null) {
      Nav.offNamed(Routes.CONTACT_LEDGER, arguments: selectedContactId.value);
    }
  }
}
