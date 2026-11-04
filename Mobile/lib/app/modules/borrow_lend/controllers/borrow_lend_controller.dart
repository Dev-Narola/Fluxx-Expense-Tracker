import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/id_utils.dart';
import 'package:flux/repository/borrow_lend_repository.dart';
import 'package:flux/app/core/services/settings_service.dart';

class BorrowLendController extends GetxController {
  BorrowLendController({required this.repository});

  final BorrowLendRepository repository;
  final contacts = <Map<String, dynamic>>[].obs;
  final summary = <String, dynamic>{}.obs;
  final recentEntries = <Map<String, dynamic>>[].obs;
  final selectedLedger = Rxn<Map<String, dynamic>>();
  final isHomeLoading = false.obs;
  final isLedgerLoading = false.obs;
  final isSaving = false.obs;
  final isSendingSms = false.obs;

  @override
  void onReady() {
    super.onReady();
    fetchHome();
  }

  Future<void> fetchHome({String? search}) async {
    isHomeLoading.value = true;
    try {
      await Future.wait([
        fetchSummary(),
        fetchContacts(search: search, showLoader: false),
        fetchRecentEntries(showLoader: false),
      ]);
    } finally {
      isHomeLoading.value = false;
    }
  }

  Future<void> fetchSummary() async {
    try {
      summary.assignAll(await repository.getSummary());
    } catch (error) {
      _showError('Failed to load borrow & lend summary.', error);
    }
  }

  Future<void> fetchContacts({String? search, bool showLoader = true}) async {
    if (showLoader) {
      isHomeLoading.value = true;
    }

    try {
      final data = await repository.getContacts(search: search);
      contacts.assignAll(
        data.map((item) => Map<String, dynamic>.from(item)).toList(),
      );
    } catch (error) {
      _showError('Failed to load contacts.', error);
    } finally {
      if (showLoader) {
        isHomeLoading.value = false;
      }
    }
  }

  Future<void> fetchRecentEntries({bool showLoader = true}) async {
    if (showLoader) {
      isHomeLoading.value = true;
    }
    try {
      final data = await repository.getEntries(limit: 8);
      recentEntries.assignAll(
        data.map((item) => Map<String, dynamic>.from(item)).toList(),
      );
    } catch (error) {
      _showError('Failed to load recent activities.', error);
    } finally {
      if (showLoader) {
        isHomeLoading.value = false;
      }
    }
  }

  Future<void> fetchContactLedger(
    String contactId, {
    bool showLoader = true,
  }) async {
    if (showLoader) {
      isLedgerLoading.value = true;
      selectedLedger.value = null;
    }

    try {
      final data = await repository.getContactLedger(contactId);
      selectedLedger.value = data;

      final contactData = data['contact'];
      if (contactData is Map) {
        final refreshedContact = Map<String, dynamic>.from(contactData);
        final refreshedId = IdUtils.safeId(refreshedContact);
        final index = contacts.indexWhere(
          (contact) => IdUtils.safeId(contact) == refreshedId,
        );

        if (index != -1) {
          contacts[index] = {...contacts[index], ...refreshedContact};
          contacts.refresh();
        }
      }
    } catch (error) {
      _showError('Failed to load contact ledger.', error);
    } finally {
      if (showLoader) {
        isLedgerLoading.value = false;
      }
    }
  }

  Future<Map<String, dynamic>?> addContact({
    required String name,
    required String phone,
    String? photoPath,
  }) async {
    isSaving.value = true;
    try {
      final contact = await repository.createContact(
        name: name,
        phone: phone,
        photoPath: photoPath,
      );
      contacts.insert(0, contact);
      await fetchSummary();
      Get.snackbar('Saved', 'Contact added to Borrow & Lend.');
      return contact;
    } catch (error) {
      _showError('Could not save contact.', error);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<Map<String, dynamic>?> addEntry(
    Map<String, dynamic> payload, {
    bool sendSms = true,
  }) async {
    isSaving.value = true;
    try {
      // We pass sendSms: false to the backend because we handle it natively now
      final entry = await repository.addEntry(payload, sendSms: false);
      await _refreshAfterMutation(contactId: payload['contact_id']?.toString());

      if (sendSms) {
        await _handleNativeSms(entry);
      }

      Get.snackbar('Saved', 'Ledger entry recorded successfully.');
      return entry;
    } catch (error) {
      _showError('Could not record ledger entry.', error);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<Map<String, dynamic>?> settleEntry(
    String entryId,
    Map<String, dynamic> payload, {
    bool sendSms = true,
    String? contactId,
  }) async {
    isSaving.value = true;
    try {
      // Pass sendSms: false to backend
      final entry = await repository.settleEntry(
        entryId,
        payload,
        sendSms: false,
      );
      await _refreshAfterMutation(contactId: contactId);

      if (sendSms) {
        await _handleNativeSms(entry, isSettlement: true);
      }

      Get.snackbar('Updated', 'Payment recorded successfully.');
      return entry;
    } catch (error) {
      _showError('Could not record payment.', error);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> deleteEntry(String entryId, {String? contactId}) async {
    isSaving.value = true;
    try {
      await repository.deleteEntry(entryId);
      await _refreshAfterMutation(contactId: contactId);
      Get.snackbar('Deleted', 'Ledger entry removed.');
    } catch (error) {
      _showError('Could not delete entry.', error);
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> sendReminder(String entryId, {String? contactId}) async {
    isSendingSms.value = true;
    try {
      // For reminders, we fetch the entry details first or use the one we have
      final entry = recentEntries.firstWhereOrNull(
        (e) => IdUtils.safeId(e) == entryId,
      );
      if (entry != null) {
        await _handleNativeSms(entry, isReminder: true);
      } else {
        // Fallback to backend if details not locally cached (though backend should be avoided for sending)
        final response = await repository.sendSms(entryId);
        Get.snackbar(
          'Reminder',
          response['message']?.toString() ?? 'SMS reminder processed.',
        );
      }
    } catch (error) {
      _showError('Could not send reminder.', error);
    } finally {
      isSendingSms.value = false;
    }
  }

  Future<void> _handleNativeSms(
    Map<String, dynamic> entry, {
    bool isSettlement = false,
    bool isReminder = false,
  }) async {
    final contact = entry['contact'] ?? (selectedLedger.value?['contact']);
    if (contact == null) return;

    final phone = contact['phone']?.toString();
    if (phone == null || phone.isEmpty) return;

    final amount = entry['amount'] ?? 0.0;
    final remaining = entry['remaining_amount'] ?? amount;
    final direction = entry['direction']?.toString() ?? 'lent';
    final reason = entry['reason']?.toString() ?? 'No reason';
    final date = DateFormat(
      'dd MMM yyyy',
    ).format(DateTime.parse(entry['date']));

    String message = '';
    if (isReminder) {
      final symbol = Get.find<SettingsService>().symbol;
      message = direction == 'lent'
          ? "Hi ${contact['name']}, a friendly reminder that $symbol$remaining is still pending for '$reason' ($date). - via Flux App"
          : "Hi ${contact['name']}, just confirming I still owe you $symbol$remaining for '$reason' ($date). - via Flux App";
    } else if (isSettlement) {
      message =
          "Payment Received! Recorded ${Get.find<SettingsService>().symbol}$amount settlement for '${contact['name']}' on $date. Balance updated. - via Flux App";
    } else {
      if (direction == 'lent') {
        message =
            "Hi ${contact['name']}, I've recorded a transaction of ${Get.find<SettingsService>().symbol}$amount (Lent) for '$reason' on $date. - via Flux App";
      } else {
        message =
            "Hi ${contact['name']}, I've recorded that I borrowed ${Get.find<SettingsService>().symbol}$amount for '$reason' on $date. - via Flux App";
      }
    }

    final Uri smsUri = Uri(
      scheme: 'sms',
      path: phone,
      queryParameters: <String, String>{'body': message},
    );

    if (await canLaunchUrl(smsUri)) {
      await launchUrl(smsUri);
    } else {
      Get.snackbar('Error', 'Could not open SMS app.');
    }
  }

  Future<void> _refreshAfterMutation({String? contactId}) async {
    await Future.wait([
      fetchSummary(),
      fetchContacts(showLoader: false),
      fetchRecentEntries(showLoader: false),
      if (contactId != null) fetchContactLedger(contactId, showLoader: false),
    ]);
  }

  void _showError(String fallback, Object error) {
    final message = error is DioException
        ? _messageFromDio(error) ?? fallback
        : fallback;
    Get.snackbar('Error', message);
  }

  String? _messageFromDio(DioException error) {
    final data = error.response?.data;
    if (data is Map<String, dynamic>) {
      final detail = data['detail'];
      if (detail is String) {
        return detail;
      }
    }
    return error.message;
  }

  @override
  void onClose() {
    contacts.clear();
    summary.clear();
    recentEntries.clear();
    selectedLedger.value = null;
    super.onClose();
  }
}
