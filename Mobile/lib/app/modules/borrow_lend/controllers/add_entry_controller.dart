import 'package:flutter/material.dart';
import 'package:flux/app/modules/wallets/views/widgets/wallet_widgets.dart';
import 'package:get/get.dart';
import '../controllers/borrow_lend_controller.dart';
import 'package:flux/app/core/utils/id_utils.dart';
import 'package:flux/app/routes/app_pages.dart';
import 'package:flux/app/core/utils/nav.dart';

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
  /// Borrowed money goes into the wallet balance (F1); repaying it takes it out again.
  final addToWallet = false.obs;
  /// The wallet the money leaves (lent) or lands in (borrowed). Starts on the active one.
  final walletId = RxnString(WalletPicker.initialWalletId);

  bool get movesMoney => direction.value == 'lent' || addToWallet.value;

  /// Set when editing an existing entry (F6).
  String? editingEntryId;
  bool get isEditMode => editingEntryId != null;

  @override
  void onInit() {
    super.onInit();
    amountController.addListener(() => update());
    final args = Get.arguments;
    if (args is Map) {
      selectedContactId.value = args['contactId']?.toString();
      final entry = args['entry'];
      if (entry is Map) _prefill(Map<String, dynamic>.from(entry));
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

  void _prefill(Map<String, dynamic> entry) {
    editingEntryId = IdUtils.safeId(entry);
    direction.value = entry['direction']?.toString() ?? 'lent';
    final amount = (entry['amount'] as num?)?.toDouble();
    if (amount != null) {
      amountController.text =
          amount == amount.roundToDouble() ? amount.toStringAsFixed(0) : amount.toString();
    }
    reasonController.text = entry['reason']?.toString() ?? '';
    final date = DateTime.tryParse(entry['date']?.toString() ?? '');
    if (date != null) transactionDate.value = date.toLocal();
    dueDate.value = DateTime.tryParse(entry['due_date']?.toString() ?? '')?.toLocal();
    sendSms.value = false;
  }

  void setDirection(String dir) {
    if (isEditMode) return; // the direction can't change after recording
    direction.value = dir;
  }

  void toggleAddToWallet(bool val) => addToWallet.value = val;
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

    final reason = reasonController.text.trim();
    if (isEditMode) {
      final updated = await borrowLendController.updateEntry(
        editingEntryId!,
        {
          'amount': amount,
          'date': transactionDate.value.toUtc().toIso8601String(),
          'due_date': dueDate.value?.toUtc().toIso8601String(),
          'reason': reason,
        },
        contactId: selectedContactId.value,
      );
      if (updated != null) Nav.back();
      return;
    }

    final result = await borrowLendController.addEntry(
      {
        'contact_id': selectedContactId.value,
        'direction': direction.value,
        'amount': amount,
        'date': transactionDate.value.toUtc().toIso8601String(),
        'due_date': dueDate.value?.toUtc().toIso8601String(),
        'reason': reason.isEmpty ? null : reason,
        if (direction.value == 'borrowed') 'add_to_wallet': addToWallet.value,
        if (movesMoney) 'wallet_id': ?WalletPicker.chosen(walletId),
      },
      sendSms: sendSms.value,
    );

    if (result != null) {
      Nav.offNamed(Routes.CONTACT_LEDGER, arguments: selectedContactId.value);
    }
  }
}
